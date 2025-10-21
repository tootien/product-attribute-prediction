#!/bin/bash

# Ki?m tra xem có d? tham s? không
if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <input_file> <output_file>"
    echo "Example: $0 UDB_20250305_Same_Mfr_MCN_Diff_UNSPSC.txt result1.txt"
    exit 1
fi

# Gán tham s? vào bi?n
INPUT_FILE="$1"
OUTPUT_FILE="$2"

# Ðu?ng d?n d?n docker-compose.yml
COMPOSE_FILE="/data/Backups/01_Config_Files/n_t_suggest/config_file/docker-compose.yml"

# Thu m?c hi?n t?i (noi dang d?ng)
CURRENT_DIR=$(pwd)

# Ki?m tra xem file input có t?n t?i trong thu m?c hi?n t?i không
if [ ! -f "$CURRENT_DIR/$INPUT_FILE" ]; then
    echo "Error: Input file not found in current directory: $CURRENT_DIR/$INPUT_FILE"
    exit 1
fi

# Ch?y l?nh docker-compose v?i volume là thu m?c hi?n t?i
docker-compose -f "$COMPOSE_FILE" run --rm -v "$CURRENT_DIR:/app/data" suggest_nt1 "$INPUT_FILE" "--output" "$OUTPUT_FILE"

# Ki?m tra k?t qu? ch?y
if [ $? -eq 0 ]; then
    echo "Prediction completed. Output saved to $CURRENT_DIR/$OUTPUT_FILE"
else
    echo "Error occurred during prediction."
fi