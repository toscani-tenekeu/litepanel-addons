#!/bin/bash
if [ -s "$LP_DATA_DIR/alerts.log" ]; then tail -40 "$LP_DATA_DIR/alerts.log"; else echo "No alerts yet."; fi
