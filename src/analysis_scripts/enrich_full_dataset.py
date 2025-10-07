#!/usr/bin/env python3
# ==============================================================================
# Performance Test Data Enrichment Script
# ==============================================================================
#
# This script enriches a CSV file containing test execution times with aggregated
# resource usage metrics queried from a Prometheus server.
#
# It reads a CSV file with raw timing data, and for each test run (each row),
# it queries Prometheus for various system metrics (CPU, RAM, Network, Disk)
# that occurred within the test's time window. It then calculates aggregated
# values (e.g., total, peak, average) and appends them as new columns to an
# output CSV file.
#
# This script should be run separately for each benchmarked tool.
#
# Usage:
#   python3 enrich_full_dataset.py <ToolName> <NetworkInterface> <DiskDevice> <InputCSVFile> <OutputCSVFile>
#
# Example:
#   python3 enrich_full_dataset.py "saltstack" "ens5" "nvme0n1" "salt_times.csv" "salt_enriched.csv"
#

import csv
import requests
import datetime
import time
import pandas as pd
import sys

# --- Argument Validation and Parsing ---
if len(sys.argv) != 6:
    print("Usage: python3 enrich_full_dataset.py <ToolName> <NetworkInterface> <DiskDevice> <InputCSVFile> <OutputCSVFile>")
    print("Example: python3 enrich_full_dataset.py \"saltstack\" \"ens5\" \"nvme0n1\" \"salt_times.csv\" \"salt_enriched.csv\"")
    sys.exit(1)

TOOL_NAME_ARG = sys.argv[1].lower()
NETWORK_INTERFACE_ARG = sys.argv[2]
DISK_DEVICE_ARG = sys.argv[3]
INPUT_CSV_FILE_ARG = sys.argv[4]
OUTPUT_CSV_FILE_ARG = sys.argv[5]

# --- Configuration ---
PROMETHEUS_URL = "http://127.0.0.1:9090" # TODO: Update with your Prometheus server URL if it's not local.
TOOL_LABEL_NAME = "tool"
ROLE_LABEL_NAME = "role"
MASTER_ROLE_VALUE = "master"
# --- End of Configuration ---

def query_prometheus_range(metric_query, start_time_str, end_time_str, step='1s'):
    """Executes a 'query_range' request to the Prometheus API."""
    try:
        start_dt = datetime.datetime.fromisoformat(start_time_str.replace('Z', '+00:00'))
        end_dt = datetime.datetime.fromisoformat(end_time_str.replace('Z', '+00:00'))
        start_ts, end_ts = int(start_dt.timestamp()), int(end_dt.timestamp())
        if end_ts <= start_ts: end_ts = start_ts + 1
        
        response = requests.get(
            f"{PROMETHEUS_URL}/api/v1/query_range",
            params={"query": metric_query, "start": start_ts, "end": end_ts, "step": step},
            timeout=60
        )
        response.raise_for_status()
        results = response.json()["data"]["result"]
        if results and results[0].get("values"):
            return [[item[0], float(item[1])] for item in results[0]["values"]]
    except Exception as e:
        print(f"  ERROR during range query for '{metric_query}': {e}")
    return []

def query_prometheus_instant(metric_query, query_time_str):
    """Executes an instant 'query' request to the Prometheus API."""
    try:
        query_ts = int(datetime.datetime.fromisoformat(query_time_str.replace('Z', '+00:00')).timestamp())
        
        print(f"    QUERYING PROMETHEUS (instant) @ {query_time_str}:")
        print(f"      Metric Query: {metric_query}")

        response = requests.get(
            f"{PROMETHEUS_URL}/api/v1/query",
            params={"query": metric_query, "time": query_ts},
            timeout=60
        )
        response.raise_for_status()
        results = response.json()["data"]["result"]
        if results:
            value = float(results[0]["value"][1])
            print(f"      INFO: Received value: {value:.3f}")
            return value
        print(f"      INFO: No results for query.")
    except Exception as e:
        print(f"  ERROR during instant query for '{metric_query}': {e}")
    return None

def get_aggregated_value(values_list, aggregation_type="max"):
    """Aggregates a list of [timestamp, value] data points."""
    if not values_list: return None
    numeric_values = [item[1] for item in values_list if isinstance(item[1], (int, float))]
    if not numeric_values: return None
    
    if aggregation_type == "max": return max(numeric_values)
    elif aggregation_type == "min": return min(numeric_values)
    elif aggregation_type == "avg": return sum(numeric_values) / len(numeric_values)
    return None

def main():
    """Main script execution function."""
    print(f"Starting data enrichment process for tool: {TOOL_NAME_ARG}")
    print(f"  Input CSV file: {INPUT_CSV_FILE_ARG}")
    print(f"  Output CSV file: {OUTPUT_CSV_FILE_ARG}")

    try:
        df_input = pd.read_csv(INPUT_CSV_FILE_ARG)
    except FileNotFoundError:
        print(f"ERROR: Input file '{INPUT_CSV_FILE_ARG}' not found."); sys.exit(1)

    enriched_data_list = []
    
    prometheus_metric_headers = [
        "TotalCpuSecondsMaster", "PeakMemoryUsageMasterGB", "TotalNetworkTrafficMasterMB",
        "MaxCpuMasterPercent", "AvgCpuMasterPercent", "MinMemAvailableMasterGB", 
        "AvgMemAvailableMasterGB", "MaxSwapUsageMasterMB", "AvgDiskReadMasterMBps", 
        "MaxDiskReadMasterMBps", "AvgDiskWriteMasterMBps", "MaxDiskWriteMasterMBps",
        "AvgDiskIoUtilMasterPercent", "MaxDiskIoUtilMasterPercent", "AvgNetReceiveMasterMBps",
        "MaxNetReceiveMasterMBps", "AvgNetTransmitMasterMBps", "MaxNetTransmitMasterMBps",
        "MaxLoad1Master", "AvgLoad1Master"
    ]
    output_headers = list(df_input.columns) + prometheus_metric_headers

    for index, row in df_input.iterrows():
        start_time_str, end_time_str = row["StartTimeRFC3339"], row["EndTimeRFC3339"]
        test_duration_sec = max(1, int(float(row["ExecutionTimeRealSec"])))
        duration_str = f"{test_duration_sec}s"
        print(f"\nProcessing row {index+1}: Test={row['TestName']}, Instances={row['InstanceCount']}")

        base_selector = f'{TOOL_LABEL_NAME}="{TOOL_NAME_ARG}",{ROLE_LABEL_NAME}="{MASTER_ROLE_VALUE}"'
        query_step = "1s"

        # --- Main Resource Cost Metrics ---
        total_cpu_seconds = query_prometheus_instant(f'sum(increase(node_cpu_seconds_total{{{base_selector},mode!="idle"}}[{duration_str}]))', end_time_str)
        peak_mem_usage_gb = query_prometheus_instant(f'max_over_time((node_memory_MemTotal_bytes{{{base_selector}}} - node_memory_MemAvailable_bytes{{{base_selector}}})[{duration_str}:1s]) / (1024*1024*1024)', end_time_str)
        total_net_traffic_mb = query_prometheus_instant(f'(increase(node_network_transmit_bytes_total{{{base_selector},device="{NETWORK_INTERFACE_ARG}"}}[{duration_str}]) + increase(node_network_receive_bytes_total{{{base_selector},device="{NETWORK_INTERFACE_ARG}"}}[{duration_str}])) / (1024*1024)', end_time_str)

        # --- Auxiliary Metrics (Average/Max) ---
        cpu_usage_values = [[ts, 100 - val * 100] for ts, val in query_prometheus_range(f'rate(node_cpu_seconds_total{{{base_selector},mode="idle"}}[1m])', start_time_str, end_time_str, step=query_step) if isinstance(val, (int, float))]
        max_cpu_master, avg_cpu_master = get_aggregated_value(cpu_usage_values, "max"), get_aggregated_value(cpu_usage_values, "avg")

        mem_avail_values = query_prometheus_range(f'node_memory_MemAvailable_bytes{{{base_selector}}} / (1024*1024*1024)', start_time_str, end_time_str, step=query_step)
        min_mem_available_master, avg_mem_available_master = get_aggregated_value(mem_avail_values, "min"), get_aggregated_value(mem_avail_values, "avg")
        
        swap_usage_values = [[ts, (val_total - val_free) / (1024*1024)] for ts, val_total, val_free in zip([v[0] for v in query_prometheus_range(f'node_memory_SwapTotal_bytes{{{base_selector}}}', start_time_str, end_time_str, step=query_step)], [v[1] for v in query_prometheus_range(f'node_memory_SwapTotal_bytes{{{base_selector}}}', start_time_str, end_time_str, step=query_step)], [v[1] for v in query_prometheus_range(f'node_memory_SwapFree_bytes{{{base_selector}}}', start_time_str, end_time_str, step=query_step)])]
        max_swap_usage_master_mb = get_aggregated_value(swap_usage_values, "max")
        
        disk_read_values = query_prometheus_range(f'rate(node_disk_read_bytes_total{{{base_selector},device="{DISK_DEVICE_ARG}"}}[1m]) / (1024*1024)', start_time_str, end_time_str, step=query_step)
        avg_disk_read_master, max_disk_read_master = get_aggregated_value(disk_read_values, "avg"), get_aggregated_value(disk_read_values, "max")
        
        disk_write_values = query_prometheus_range(f'rate(node_disk_written_bytes_total{{{base_selector},device="{DISK_DEVICE_ARG}"}}[1m]) / (1024*1024)', start_time_str, end_time_str, step=query_step)
        avg_disk_write_master, max_disk_write_master = get_aggregated_value(disk_write_values, "avg"), get_aggregated_value(disk_write_values, "max")
        
        disk_io_util_values = query_prometheus_range(f'rate(node_disk_io_time_seconds_total{{{base_selector},device="{DISK_DEVICE_ARG}"}}[1m]) * 100', start_time_str, end_time_str, step=query_step)
        avg_disk_io_util_master, max_disk_io_util_master = get_aggregated_value(disk_io_util_values, "avg"), get_aggregated_value(disk_io_util_values, "max")

        net_recv_values = query_prometheus_range(f'rate(node_network_receive_bytes_total{{{base_selector},device="{NETWORK_INTERFACE_ARG}"}}[1m]) / (1024*1024)', start_time_str, end_time_str, step=query_step)
        avg_net_recv_master, max_net_recv_master = get_aggregated_value(net_recv_values, "avg"), get_aggregated_value(net_recv_values, "max")
        
        net_trans_values = query_prometheus_range(f'rate(node_network_transmit_bytes_total{{{base_selector},device="{NETWORK_INTERFACE_ARG}"}}[1m]) / (1024*1024)', start_time_str, end_time_str, step=query_step)
        avg_net_trans_master, max_net_trans_master = get_aggregated_value(net_trans_values, "avg"), get_aggregated_value(net_trans_values, "max")

        load1_values = query_prometheus_range(f'node_load1{{{base_selector}}}', start_time_str, end_time_str, step=query_step)
        max_load1_master, avg_load1_master = get_aggregated_value(load1_values, "max"), get_aggregated_value(load1_values, "avg")
        
        current_row_enriched_data = dict(row)
        current_row_enriched_data.update({
            "TotalCpuSecondsMaster": f"{total_cpu_seconds:.3f}" if total_cpu_seconds is not None else 'N/A',
            "PeakMemoryUsageMasterGB": f"{peak_mem_usage_gb:.3f}" if peak_mem_usage_gb is not None else 'N/A',
            "TotalNetworkTrafficMasterMB": f"{total_net_traffic_mb:.3f}" if total_net_traffic_mb is not None else 'N/A',
            "MaxCpuMasterPercent": f"{max_cpu_master:.2f}" if max_cpu_master is not None else 'N/A',
            "AvgCpuMasterPercent": f"{avg_cpu_master:.2f}" if avg_cpu_master is not None else 'N/A',
            "MinMemAvailableMasterGB": f"{get_aggregated_value(mem_avail_values, 'min'):.2f}" if mem_avail_values else 'N/A',
            "AvgMemAvailableMasterGB": f"{avg_mem_available_master:.2f}" if avg_mem_available_master is not None else 'N/A',
            "MaxSwapUsageMasterMB": f"{max_swap_usage_master_mb:.2f}" if max_swap_usage_master_mb is not None else 'N/A',
            "AvgDiskReadMasterMBps": f"{avg_disk_read_master:.2f}" if avg_disk_read_master is not None else 'N/A',
            "MaxDiskReadMasterMBps": f"{max_disk_read_master:.2f}" if max_disk_read_master is not None else 'N/A',
            "AvgDiskWriteMasterMBps": f"{avg_disk_write_master:.2f}" if avg_disk_write_master is not None else 'N/A',
            "MaxDiskWriteMasterMBps": f"{max_disk_write_master:.2f}" if max_disk_write_master is not None else 'N/A',
            "AvgDiskIoUtilMasterPercent": f"{avg_disk_io_util_master:.2f}" if avg_disk_io_util_master is not None else 'N/A',
            "MaxDiskIoUtilMasterPercent": f"{max_disk_io_util_master:.2f}" if max_disk_io_util_master is not None else 'N/A',
            "AvgNetReceiveMasterMBps": f"{avg_net_recv_master:.2f}" if avg_net_recv_master is not None else 'N/A',
            "MaxNetReceiveMasterMBps": f"{max_net_recv_master:.2f}" if max_net_recv_master is not None else 'N/A',
            "AvgNetTransmitMasterMBps": f"{avg_net_trans_master:.2f}" if avg_net_trans_master is not None else 'N/A',
            "MaxNetTransmitMasterMBps": f"{max_net_trans_master:.2f}" if max_net_trans_master is not None else 'N/A',
            "MaxLoad1Master": f"{max_load1_master:.2f}" if max_load1_master is not None else 'N/A',
            "AvgLoad1Master": f"{avg_load1_master:.2f}" if avg_load1_master is not None else 'N/A'
        })
        enriched_data_list.append(current_row_enriched_data)
        
        time.sleep(0.1)

    df_output = pd.DataFrame(enriched_data_list, columns=output_headers).fillna('N/A')

    try:
        df_output.to_csv(OUTPUT_CSV_FILE_ARG, index=False, float_format='%.3f')
        print(f"\nEnrichment complete. Enriched data saved to: {OUTPUT_CSV_FILE_ARG}")
    except Exception as e:
        print(f"ERROR while saving the CSV file '{OUTPUT_CSV_FILE_ARG}': {e}")

if __name__ == "__main__":
    main()