#!/bin/bash
# ==============================================================================
# CM Tool Performance Benchmark Test Runner
# ==============================================================================
#
# This script executes a given command for a configuration management tool test,
# measures its real execution time, and records the results along with
# start/end timestamps into a CSV file. It also saves the full command output
# to a separate log file.
#
# Usage:
#   ./run_benchmark_test.sh "ToolName" "TestName" "InstanceCount" "CommandToExecute"
#
# Example:
#   ./run_benchmark_test.sh "Ansible" "Test2_SimpleChange" "10" "ansible-playbook -i inv.ini simple_change.yml"
#

# --- Argument Validation ---
if [ "$#" -ne 4 ]; then
    echo "ERROR: Invalid number of arguments."
    echo "Usage: $0 \"ToolName\" \"TestName\" \"InstanceCount\" \"CommandToExecute\""
    exit 1
fi

TOOL_NAME="$1"
TEST_NAME="$2"
INSTANCE_COUNT="$3"
COMMAND_TO_EXECUTE="$4"

# --- File Configuration ---
# Name of the main CSV file where all time results will be appended.
RESULTS_CSV_FILE="all_time_results.csv" # Renamed for clarity

# Generate a unique log file name based on the test parameters.
# Replace spaces and special characters with underscores.
LOG_FILE_BASENAME=$(echo "${TOOL_NAME}_${TEST_NAME}_${INSTANCE_COUNT}" | sed 's/[^a-zA-Z0-9_.-]/_/g')
OUTPUT_LOG_FILE="${LOG_FILE_BASENAME}_output.log"

# --- Test Execution and Timing ---
echo "--------------------------------------------------------------------------------"
echo "Starting Test..."
echo "Tool:              $TOOL_NAME"
echo "Test Name:         $TEST_NAME"
echo "Instance Count:    $INSTANCE_COUNT"
echo "Command:           $COMMAND_TO_EXECUTE"
echo "Command output will be saved to: $OUTPUT_LOG_FILE"
echo "--------------------------------------------------------------------------------"

# Record the start time of the operation.
START_TIME_RFC3339=$(date --rfc-3339=seconds | sed 's/ /T/')
echo "Start Time (RFC3339): $START_TIME_RFC3339"

# Execute the actual test command, measure its duration with `time`,
# and capture the `time` command's output (stderr) into a variable.
# The command's own output (stdout and stderr) is redirected to the log file.
TIME_OUTPUT=$( { time (eval "$COMMAND_TO_EXECUTE" > "$OUTPUT_LOG_FILE" 2>&1) ; } 2>&1 )

# Record the end time of the operation.
END_TIME_RFC3339=$(date --rfc-3339=seconds | sed 's/ /T/')
echo "End Time (RFC3339): $END_TIME_RFC3339"

# --- Time Parsing Function ---
# Converts time format (e.g., '1m2.345s' or '2.345s') into seconds.
time_to_seconds() {
    local time_str=$1
    local minutes=$(echo "$time_str" | sed -n 's/^\([0-9]\+\)m\([0-9\.]\+\)s$/\1/p')
    local seconds_part=$(echo "$time_str" | sed -n 's/^\([0-9]\+\)m\([0-9\.]\+\)s$/\2/p')

    if [[ -n "$minutes" && -n "$seconds_part" ]]; then
        echo $(awk "BEGIN {print $minutes*60 + $seconds_part}")
    else
        local seconds_only=$(echo "$time_str" | sed -n 's/^\([0-9\.]\+\)s$/\1/p')
        if [[ -n "$seconds_only" ]]; then
            echo "$seconds_only"
        else
            echo "0.000" # Return 0 if parsing fails
        fi
    fi
}

# --- Process and Save Results ---
REAL_TIME_STR=$(echo "$TIME_OUTPUT" | grep '^real' | awk '{print $2}')
if [[ -z "$REAL_TIME_STR" ]]; then
    echo "ERROR: Failed to parse 'real' time from the 'time' command output."
    echo "Full output from 'time' (may also contain errors from the command itself):"
    echo "$TIME_OUTPUT"
    REAL_TIME_SEC="ERROR"
else
    REAL_TIME_SEC=$(time_to_seconds "$REAL_TIME_STR")
fi

# Create CSV headers if the file doesn't exist.
if [ ! -f "$RESULTS_CSV_FILE" ]; then
  echo "Tool,TestName,InstanceCount,ExecutionTimeRealSec,StartTimeRFC3339,EndTimeRFC3339" > "$RESULTS_CSV_FILE"
fi

# Append the new result row to the CSV file.
echo "\"$TOOL_NAME\",\"$TEST_NAME\",\"$INSTANCE_COUNT\",\"$REAL_TIME_SEC\",\"$START_TIME_RFC3339\",\"$END_TIME_RFC3339\"" >> "$RESULTS_CSV_FILE"

# --- On-Screen Summary ---
echo "--------------------------------------------------------------------------------"
echo "Test Summary:"
echo "Tool:              $TOOL_NAME"
echo "Test Name:         $TEST_NAME"
echo "Instance Count:    $INSTANCE_COUNT"
echo "Start Time:        $START_TIME_RFC3339"
echo "End Time:          $END_TIME_RFC3339"
echo "Duration (real):   $REAL_TIME_STR ($REAL_TIME_SEC s)"
echo "Time results saved to: $RESULTS_CSV_FILE"
echo "Command output saved to: $OUTPUT_LOG_FILE"
echo "--------------------------------------------------------------------------------"
echo