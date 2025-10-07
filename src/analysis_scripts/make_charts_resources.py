#!/usr/bin/env python3
# ==============================================================================
# Resource Usage Chart Generation Script
# ==============================================================================
#
# This script reads an averaged data file (CSV) and generates a series of
# line charts visualizing various resource usage metrics.
#
# It performs the following steps:
# 1. Loads the averaged results from a CSV file.
# 2. Excludes specified tests (e.g., ad-hoc commands) from the summary analysis.
# 3. Iterates through a predefined list of resource metrics.
# 4. For each metric, it calculates the overall mean and the standard deviation
#    of that mean across all tests.
# 5. Generates and saves a line chart with an error band (representing the
#    standard deviation) for each metric, comparing the three CM tools across
#    different scales (10, 50, 150 nodes).
#
# Usage:
#   python3 make_charts_resources.py
#
# Make sure the input CSV file specified in the CONFIGURATION section exists.
#

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
import os

# --- CONFIGURATION ---
# Input file containing the averaged data for each test run.
INPUT_FILENAME = 'all_data_averaged.csv' # TODO: Verify this is the correct input file name.

# Output directory where the generated charts will be saved.
OUTPUT_FOLDER = 'final_resource_charts'

# Name of the test to be excluded from all summary calculations.
# Ad-hoc test is excluded because its resource profile is not representative
# of declarative configuration management tasks.
TEST_TO_EXCLUDE = 'test8_ad_hoc_uptime'

# 1. List of auxiliary metrics to EXCLUDE from chart generation.
#    These are typically 'max' values that might be less informative
#    for an overall trend analysis compared to 'average' values.
METRICS_TO_EXCLUDE = {
    'MaxCpuMasterPercent',
    'MinMemAvailableMasterGB',
    'MaxDiskReadMasterMBps',
    'MaxDiskWriteMasterMBps',
    'MaxDiskIoUtilMasterPercent',
    'MaxNetReceiveMasterMBps',
    'MaxNetTransmitMasterMBps',
    'MaxLoad1Master'
}

# 2. Dictionary mapping metric names to their formal chart titles.
CHART_TITLES = {
    'TotalCpuSecondsMaster': 'Total CPU Work (s) - Mean and Standard Deviation',
    'PeakMemoryUsageMasterGB': 'Peak RAM Usage (GB) - Mean and Standard Deviation',
    'TotalNetworkTrafficMasterMB': 'Total Network Traffic (MB) - Mean and Standard Deviation',
    'AvgCpuMasterPercent': 'Average CPU Usage (%) - Mean and Standard Deviation',
    'AvgMemAvailableMasterGB': 'Average Available RAM (GB) - Mean and Standard Deviation',
    'MaxSwapUsageMasterMB': 'Maximum SWAP Usage (MB) - Mean and Standard Deviation',
    'AvgDiskReadMasterMBps': 'Average Disk Read Speed (MB/s) - Mean and Standard Deviation',
    'AvgDiskWriteMasterMBps': 'Average Disk Write Speed (MB/s) - Mean and Standard Deviation',
    'AvgDiskIoUtilMasterPercent': 'Average Disk I/O Utilization (%) - Mean and Standard Deviation',
    'AvgNetReceiveMasterMBps': 'Average Data Receive Rate (MB/s) - Mean and Standard Deviation',
    'AvgNetTransmitMasterMBps': 'Average Data Transmit Rate (MB/s) - Mean and Standard Deviation',
    'AvgLoad1Master': 'Average System Load (load average) - Mean and Standard Deviation'
}

# Consistent color palette for the tools.
TOOL_COLORS = {
    'Saltstack': '#F2B705',
    'Ansible': '#F22F05',
    'Puppet': '#04ADBF'
}

def get_unit_from_metric_name(metric_name):
    """Helper function to infer the unit from a metric's name."""
    name_lower = metric_name.lower()
    if 'load' in name_lower:
        return 'load average'
    if 'gb' in name_lower:
        return 'GB'
    if 'mbps' in name_lower:
        return 'MB/s'
    if 'mb' in name_lower:
        return 'MB'
    if 'percent' in name_lower:
        return '%'
    if 'seconds' in name_lower:
        return 's'
    return 'unit'

def create_chart_for_metric(df_aggregated, base_metric_name, colors, target_folder):
    """Creates and saves a single line chart with an error band for a given metric."""
    unit = get_unit_from_metric_name(base_metric_name)
    
    title = CHART_TITLES.get(base_metric_name, f'Average Usage: {base_metric_name}')
    print(f"-> Creating chart: {title}")

    fig, ax = plt.subplots(figsize=(16, 9)) # Using a 16:9 aspect ratio is good for presentations
    tools = sorted(df_aggregated['Tool'].unique())

    for tool in tools:
        tool_data = df_aggregated[df_aggregated['Tool'] == tool].sort_values('InstanceCount')
        
        x = tool_data['InstanceCount']
        y = tool_data['AveragedMean']
        std_dev = tool_data['StdDevOfMean']
        color = colors.get(tool, 'gray')
        
        ax.plot(x, y, marker='o', linestyle='-', label=tool, color=color)
        ax.fill_between(x, y - std_dev, y + std_dev, color=color, alpha=0.2)

    ax.set_ylabel(f'Average Value ({unit})')
    ax.set_xlabel('Number of Instances')
    ax.set_title(title, pad=20)
    ax.set_xticks(sorted(df_aggregated['InstanceCount'].unique()))
    ax.legend(title='Tool')
    ax.grid(True, which='both', linestyle='--', alpha=0.7)
    fig.tight_layout()

    chart_filename = f"summary_{base_metric_name}.png"
    save_path = os.path.join(target_folder, chart_filename)
    plt.savefig(save_path, dpi=300) # Save with high resolution
    plt.close(fig)

# --- Main Script Execution ---
if __name__ == "__main__":
    try:
        df_from_file = pd.read_csv(INPUT_FILENAME)
        print(f"Successfully loaded file '{INPUT_FILENAME}'.")

        df_filtered = df_from_file[df_from_file['TestName'] != TEST_TO_EXCLUDE].copy()
        print(f"Excluded data from test: '{TEST_TO_EXCLUDE}'.")

        df_filtered['Tool'] = df_filtered['Tool'].str.capitalize()
        
        if not os.path.exists(OUTPUT_FOLDER):
            os.makedirs(OUTPUT_FOLDER)
            print(f"Created output folder: '{OUTPUT_FOLDER}'")

        mean_columns = [col for col in df_from_file.columns if col.endswith('_mean')]
        mean_columns.remove('ExecutionTimeRealSec_mean')
        
        print("\nStarting chart generation for the following metrics...")
        print("-" * 50)

        for mean_col in mean_columns:
            base_metric_name = mean_col.replace('_mean', '')
            std_col = base_metric_name + '_std'
            
            if base_metric_name in METRICS_TO_EXCLUDE:
                print(f"Skipping metric '{base_metric_name}' as per configuration.")
                continue
            
            if std_col not in df_filtered.columns:
                continue

            variance_col = base_metric_name + '_variance'
            df_filtered[variance_col] = df_filtered[std_col]**2
            
            df_aggregated = df_filtered.groupby(['Tool', 'InstanceCount']).agg(
                AveragedMean=(mean_col, 'mean'),
                TotalVariance=(variance_col, 'sum'),
                TestCount=(mean_col, 'size')
            ).reset_index()
            
            df_aggregated['VarianceOfMean'] = df_aggregated['TotalVariance'] / (df_aggregated['TestCount'] ** 2)
            df_aggregated['StdDevOfMean'] = np.sqrt(df_aggregated['VarianceOfMean'])
            
            create_chart_for_metric(df_aggregated, base_metric_name, TOOL_COLORS, OUTPUT_FOLDER)

        print("-" * 50)
        print("\nGeneration of all resource usage charts is complete!")

    except FileNotFoundError:
        print(f"ERROR: Input file '{INPUT_FILENAME}' not found.")
    except Exception as e:
        print(f"An unexpected error occurred: {e}")