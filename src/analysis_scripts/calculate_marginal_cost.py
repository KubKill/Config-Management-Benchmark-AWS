#!/usr/bin/env python3
# ==============================================================================
# Marginal Cost Analysis Script
# ==============================================================================
#
# This script reads an averaged data file (CSV) and calculates the marginal
# cost for key performance metrics across different scales (10, 50, 150 nodes).
#
# It first aggregates the results from all individual tests by summing or
# maximizing the values for each tool and scale combination. Then, it computes
# the marginal cost per added node for two intervals: 10 -> 50 nodes and
# 50 -> 150 nodes.
#
# Usage:
#   python3 calculate_marginal_cost.py
#
# The script uses a hardcoded input file name defined in the Configuration section.
#

import pandas as pd
import numpy as np

# --- Configuration ---
INPUT_FILE_NAME = 'all_data_averaged.csv' # Your input file with averaged data for all 8 tests

# List of metrics to be aggregated by SUMMING
METRICS_TO_SUM = [
    'ExecutionTimeRealSec_mean',
    'TotalCpuSecondsMaster_mean',
    'TotalNetworkTrafficMasterMB_mean'
]
# List of metrics to be aggregated by taking the MAXIMUM value
METRICS_TO_MAXIMIZE = [
    'PeakMemoryUsageMasterGB_mean',
    'MaxCpuMasterPercent_mean',
    'MaxLoad1Master_mean'
]

SCALES = [10, 50, 150]
# --- End of Configuration ---

def calculate_marginal_cost(df_aggregated, metric):
    """
    Calculates the marginal cost based on a DataFrame with aggregated values.
    """
    results = []
    tools = sorted(df_aggregated['Tool'].unique())

    for tool in tools:
        df_tool = df_aggregated[df_aggregated['Tool'] == tool].set_index('InstanceCount')
        
        if not all(scale in df_tool.index for scale in SCALES):
            continue
            
        # Interval 10 -> 50
        metric_increase_1 = df_tool.loc[SCALES[1]][metric] - df_tool.loc[SCALES[0]][metric]
        marginal_cost_1 = metric_increase_1 / (SCALES[1] - SCALES[0])
        results.append({
            'Tool': tool,
            'Scale Interval': f'{SCALES[0]} -> {SCALES[1]}',
            f'Marginal Cost [{metric}]': marginal_cost_1
        })

        # Interval 50 -> 150
        metric_increase_2 = df_tool.loc[SCALES[2]][metric] - df_tool.loc[SCALES[1]][metric]
        marginal_cost_2 = metric_increase_2 / (SCALES[2] - SCALES[1])
        results.append({
            'Tool': tool,
            'Scale Interval': f'{SCALES[1]} -> {SCALES[2]}',
            f'Marginal Cost [{metric}]': marginal_cost_2
        })
    return pd.DataFrame(results)

# --- Main Script Body ---
if __name__ == "__main__":
    try:
        # Step 1: Load the averaged data from the 8 tests
        df_averaged = pd.read_csv(INPUT_FILE_NAME)
        # Standardize tool names
        df_averaged['Tool'] = df_averaged['Tool'].str.capitalize()
        print(f"Successfully loaded file '{INPUT_FILE_NAME}'.\n")

        # Step 2: Aggregate the data (summation and maximization)
        
        # Ensure metric columns are numeric
        for col in METRICS_TO_SUM + METRICS_TO_MAXIMIZE:
            df_averaged[col] = pd.to_numeric(df_averaged[col], errors='coerce')
        
        # Aggregate by summing
        sum_agg = df_averaged.groupby(['Tool', 'InstanceCount'])[METRICS_TO_SUM].sum()
        
        # Aggregate by maximizing
        max_agg = df_averaged.groupby(['Tool', 'InstanceCount'])[METRICS_TO_MAXIMIZE].max()
        
        # Combine the aggregated results
        df_aggregated = pd.concat([sum_agg, max_agg], axis=1).reset_index()
        
        print("Aggregated (summed/maximized) values for each combination:")
        print(df_aggregated.to_string())
        print("\n" + "="*60 + "\n")

        # Step 3: Calculate and display the marginal costs for each metric
        all_metrics_to_analyze = METRICS_TO_SUM + METRICS_TO_MAXIMIZE
        
        for metric in all_metrics_to_analyze:
            print("-" * 50)
            print(f"Marginal Cost Analysis for Metric: {metric}")
            print("-" * 50)
            
            df_marginal_cost = calculate_marginal_cost(df_aggregated, metric)
            
            if not df_marginal_cost.empty:
                print(df_marginal_cost.to_string(index=False, float_format="%.4f"))
            else:
                print("Could not calculate marginal cost.")
            print("\n")

    except FileNotFoundError:
        print(f"ERROR: Input file '{INPUT_FILE_NAME}' not found.")
    except KeyError as e:
        print(f"ERROR: Column {e} not found in the CSV file.")
    except Exception as e:
        print(f"An unexpected error occurred: {e}")