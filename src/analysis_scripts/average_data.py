#!/usr/bin/env python3
# ==============================================================================
# Performance Test Data Aggregation Script
# ==============================================================================
#
# This script reads an enriched CSV file containing data from multiple test runs
# (repetitions) and calculates the mean and standard deviation for each metric.
#
# It groups the data by 'Tool', 'TestName', and 'InstanceCount', then aggregates
# all numerical metrics to produce a final, averaged dataset ready for plotting
# and analysis.
#
# Usage:
#   python3 average_data.py
#
# (Ensure the input file name is correctly set in the Configuration section below)
#

import pandas as pd

# --- Configuration ---
# Name of the input CSV file (should contain enriched data with all repetitions).
input_filename = 'all_data_enriched.csv'
# Name of the output file where the averaged results will be saved.
output_filename = 'all_data_averaged.csv'
# --- End of Configuration ---

try:
    # Read the data from the input CSV file into a pandas DataFrame.
    df = pd.read_csv(input_filename)
    print(f"Successfully loaded file '{input_filename}'.")

    # Columns to group the data by.
    grouping_columns = ['Tool', 'TestName', 'InstanceCount']

    # Automatically identify metric columns to aggregate
    # (all columns except the grouping columns and timestamp columns).
    aggregation_columns = [
        col for col in df.columns
        if col not in grouping_columns + ['StartTimeRFC3-39', 'EndTimeRFC3339']
    ]
    
    # Ensure all aggregation columns are numeric, coercing errors to NaN
    for col in aggregation_columns:
        df[col] = pd.to_numeric(df[col], errors='coerce')
    
    print(f"Grouping by: {grouping_columns}")
    print(f"Calculating mean and standard deviation for: {aggregation_columns}")

    # Group the data and calculate the mean and standard deviation ('std')
    # for all identified metric columns.
    results = df.groupby(grouping_columns)[aggregation_columns].agg(['mean', 'std'])

    # To make the column names in the output CSV file readable (e.g., 'ExecutionTimeRealSec_mean'),
    # we flatten the multi-level column names into a single level.
    results.columns = ['_'.join(col).strip() for col in results.columns.values]

    # Move the grouping columns from the index to regular columns.
    results = results.reset_index()

    # Save the processed data to a new CSV file.
    results.to_csv(output_filename, index=False, float_format='%.4f')
    
    print("-" * 50)
    print(f"Analysis complete! Results have been saved to '{output_filename}'.")
    print("First 5 rows of the results:")
    print(results.head())
    print("-" * 50)


except FileNotFoundError:
    print(f"ERROR: File not found: '{input_filename}'. Please make sure the file is in the same directory as the script and the name is correct.")
except Exception as e:
    print(f"An unexpected error occurred: {e}")