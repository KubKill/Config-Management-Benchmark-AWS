#!/usr/bin/env python3
# ==============================================================================
# Execution Time Chart Generation Script
# ==============================================================================
#
# This script reads an aggregated CSV file with averaged performance test data
# (mean and standard deviation) and generates a series of charts to visualize
# the execution time results.
#
# It creates:
# 1. A separate bar chart for each individual test scenario.
# 2. Three types of summary charts for the total execution time of all tests:
#    a) A grouped bar chart with error bars.
#    b) A simple line chart showing trends.
#    c) A line chart with a shaded error area representing std. deviation.
#
# ACTION REQUIRED:
# - Ensure the input CSV file name is correct.
# - Ensure the output folder name is desired.
#

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
import os

# --- Configuration ---

# TODO: Verify the input file name. This should be the CSV with mean and std dev values.
input_filename = 'all_data_averaged.csv'
output_folder = 'charts_execution_time' # Renamed for clarity

# Consistent color palette for the tools (keys are capitalized)
tool_colors = {
    'Saltstack': '#F2B705',
    'Ansible': '#F22F05',
    'Puppet': '#04ADBF'
}

# Dictionary for mapping technical test names to descriptive chart titles
test_titles = {
    'test1_motd_add_line': 'Test 1 - Set MOTD',
    'test2_nginx_install': 'Test 2 - Install Nginx Package',
    'test3_nginx_restart_only': 'Test 3 - Restart Nginx Service',
    'test4_small_file_distribute': 'Test 4 - Distribute Small File (KB)',
    'test5_medium_file_distribute': 'Test 5 - Distribute Medium File (MB)',
    'test6_nginx_full_setup': 'Test 6 - Full Nginx Deployment',
    'test7_nginx_full_setup_repeat': 'Test 7 - Idempotency Check (Repeat Deployment)',
    'test8_ad_hoc_uptime': 'Test 8 - Ad-Hoc Command'
}


def create_individual_bar_charts(df, colors, target_folder):
    """Generates 8 separate bar charts for each test's execution time."""
    print("Generating individual bar charts for each test...")
    test_names = df['TestName'].unique()
    
    for test_name in test_names:
        descriptive_title = test_titles.get(test_name, test_name)
        print(f"-> Creating chart for: {descriptive_title}")
        
        test_df = df[df['TestName'] == test_name].sort_values('InstanceCount')
        tools = sorted(test_df['Tool'].unique())
        instance_counts = sorted(test_df['InstanceCount'].unique())
        
        x = np.arange(len(instance_counts))
        bar_width = 0.25
        fig, ax = plt.subplots(figsize=(12, 7))

        for i, tool in enumerate(tools):
            tool_data = test_df[test_df['Tool'] == tool]
            tool_data = tool_data.set_index('InstanceCount').reindex(instance_counts).reset_index()
            means = tool_data['ExecutionTimeRealSec_mean']
            std_devs = tool_data['ExecutionTimeRealSec_std']
            
            position = x - bar_width + (i * bar_width)
            
            ax.bar(position, means, bar_width,
                   label=tool,
                   color=colors.get(tool, 'gray'),
                   yerr=std_devs,
                   capsize=5,
                   edgecolor='black')

        ax.set_ylabel('Mean Execution Time (seconds)')
        ax.set_xlabel('Number of Instances')
        ax.set_title(f'Execution Time: {descriptive_title}', pad=20)
        ax.set_xticks(x)
        ax.set_xticklabels(instance_counts)
        ax.legend(title='Tool')
        ax.grid(axis='y', linestyle='--', alpha=0.7)
        fig.tight_layout()
        
        chart_filename = f"{test_name}.png"
        save_path = os.path.join(target_folder, chart_filename)
        plt.savefig(save_path)
        plt.close(fig)

    print("Finished generating individual charts.\n")


def aggregate_summary_data(df):
    """Helper function to aggregate data for the summary charts."""
    df['ExecutionTimeRealSec_variance'] = df['ExecutionTimeRealSec_std']**2
    summary_df = df.groupby(['Tool', 'InstanceCount']).agg(
        TotalMeanTime=('ExecutionTimeRealSec_mean', 'sum'),
        TotalVariance=('ExecutionTimeRealSec_variance', 'sum')
    ).reset_index()
    summary_df['TotalStdDev'] = np.sqrt(summary_df['TotalVariance'])
    return summary_df


def create_summary_bar_chart(summary_df, colors, target_folder):
    """Creates a single bar chart with the summed execution time."""
    print("Generating summary bar chart...")
    
    tools = sorted(summary_df['Tool'].unique())
    instance_counts = sorted(summary_df['InstanceCount'].unique())
    
    x = np.arange(len(instance_counts))
    bar_width = 0.25
    fig, ax = plt.subplots(figsize=(12, 7))

    for i, tool in enumerate(tools):
        tool_data = summary_df[summary_df['Tool'] == tool]
        tool_data = tool_data.set_index('InstanceCount').reindex(instance_counts).reset_index()
        sum_of_means = tool_data['TotalMeanTime']
        total_std_dev = tool_data['TotalStdDev']
        
        position = x - bar_width + (i * bar_width)
        
        ax.bar(position, sum_of_means, bar_width,
               label=tool,
               color=colors.get(tool, 'gray'),
               yerr=total_std_dev,
               capsize=5,
               edgecolor='black')

    ax.set_ylabel('Total Execution Time (seconds)')
    ax.set_xlabel('Number of Instances')
    ax.set_title('Summed Execution Time for All Tests', pad=20)
    ax.set_xticks(x)
    ax.set_xticklabels(instance_counts)
    ax.legend(title='Tool')
    ax.grid(axis='y', linestyle='--', alpha=0.7)
    fig.tight_layout()
    
    chart_filename = "summary_execution_time_BAR.png"
    save_path = os.path.join(target_folder, chart_filename)
    plt.savefig(save_path)
    plt.close(fig)
    print(f"-> Finished. Chart saved as: {save_path}\n")


def create_summary_line_chart(summary_df, colors, target_folder):
    """Creates a line chart with the summed execution time, without error bars."""
    print("Generating summary line chart...")
    
    fig, ax = plt.subplots(figsize=(12, 7))
    tools = sorted(summary_df['Tool'].unique())
    
    for tool in tools:
        tool_data = summary_df[summary_df['Tool'] == tool].sort_values('InstanceCount')
        ax.plot(tool_data['InstanceCount'], tool_data['TotalMeanTime'],
                marker='o', linestyle='-', label=tool, color=colors.get(tool, 'gray'))

    ax.set_ylabel('Total Execution Time (seconds)')
    ax.set_xlabel('Number of Instances')
    ax.set_title('Summed Execution Time for All Tests (Line Chart)', pad=20)
    ax.set_xticks(sorted(summary_df['InstanceCount'].unique()))
    ax.legend(title='Tool')
    ax.grid(True, which='both', linestyle='--', alpha=0.7)
    fig.tight_layout()

    chart_filename = "summary_execution_time_LINE.png"
    save_path = os.path.join(target_folder, chart_filename)
    plt.savefig(save_path)
    plt.close(fig)
    print(f"-> Finished. Chart saved as: {save_path}\n")
    
    
def create_line_chart_with_error_area(summary_df, colors, target_folder):
    """Creates a line chart with a shaded error area (std dev)."""
    print("Generating summary line chart with error area...")
    
    fig, ax = plt.subplots(figsize=(12, 7))
    tools = sorted(summary_df['Tool'].unique())

    for tool in tools:
        tool_data = summary_df[summary_df['Tool'] == tool].sort_values('InstanceCount')
        
        x = tool_data['InstanceCount']
        y = tool_data['TotalMeanTime']
        std_dev = tool_data['TotalStdDev']
        color = colors.get(tool, 'gray')
        
        ax.plot(x, y, marker='o', linestyle='-', label=tool, color=color)
        ax.fill_between(x, y - std_dev, y + std_dev, color=color, alpha=0.2)

    ax.set_ylabel('Total Execution Time (seconds)')
    ax.set_xlabel('Number of Instances')
    ax.set_title('Summed Execution Time with Error Area (Std. Deviation)', pad=20)
    ax.set_xticks(sorted(summary_df['InstanceCount'].unique()))
    ax.legend(title='Tool')
    ax.grid(True, which='both', linestyle='--', alpha=0.7)
    fig.tight_layout()

    chart_filename = "summary_execution_time_ERROR_AREA.png"
    save_path = os.path.join(target_folder, chart_filename)
    plt.savefig(save_path)
    plt.close(fig)
    print(f"-> Finished. Chart saved as: {save_path}\n")
    

# --- Main Script Execution ---
if __name__ == "__main__":
    try:
        data = pd.read_csv(input_filename)
        print(f"Successfully loaded '{input_filename}'.")
        
        # Capitalize tool names for consistent coloring and legend
        data['Tool'] = data['Tool'].str.capitalize()
        
        if not os.path.exists(output_folder):
            os.makedirs(output_folder)
            print(f"Created output directory: '{output_folder}'")
        
        # Generate individual charts
        create_individual_bar_charts(data, tool_colors, output_folder)
        
        # Aggregate data for summary charts (do this only once)
        summary_data = aggregate_summary_data(data)
        
        # Generate all three types of summary charts
        create_summary_bar_chart(summary_data, tool_colors, output_folder)
        create_summary_line_chart(summary_data, tool_colors, output_folder)
        create_line_chart_with_error_area(summary_data, tool_colors, output_folder)
        
        print("All charts have been generated successfully!")

    except FileNotFoundError:
        print(f"ERROR: Input file '{input_filename}' not found.")
    except Exception as e:
        print(f"An unexpected error occurred: {e}")