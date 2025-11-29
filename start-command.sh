#!/bin/bash
set -e

# Configuration
PORT=${PORT:-3000}
TIMEOUT_MS=${TIMEOUT_MS:-60000}
WORKSPACE_DIR=${WORKSPACE_DIR:-/home/user/workspace}

cd "$WORKSPACE_DIR"
echo "Working directory: $(pwd)" | tee -a /tmp/dev-server.log

# Clear old logs
> /tmp/dev-server.log

# Kill any existing process on port
lsof -ti:$PORT | xargs kill -9 2>/dev/null || true

# Check if dev script exists
if ! grep -q '"dev"' package.json; then
  echo "ERROR: No 'dev' script found in package.json" | tee -a /tmp/dev-server.log
  echo "Available scripts:" | tee -a /tmp/dev-server.log
  cat package.json | grep -A 10 '"scripts"' | tee -a /tmp/dev-server.log
  exit 1
fi

# Start the dev server
# Set HOST to 0.0.0.0 to allow external connections
echo "Starting dev server on port $PORT..." | tee -a /tmp/dev-server.log
export HOST=0.0.0.0
nohup bun --bun run dev >> /tmp/dev-server.log 2>&1 &
DEV_PID=$!
echo $DEV_PID > /tmp/dev-server.pid
echo "Dev server started with PID: $DEV_PID (listening on 0.0.0.0:$PORT)" | tee -a /tmp/dev-server.log

# Wait for server to be ready
TIMEOUT_SECONDS=$((TIMEOUT_MS / 1000))
counter=0

echo "Waiting for server to be ready (timeout: ${TIMEOUT_SECONDS}s)..." | tee -a /tmp/dev-server.log

while [ $counter -lt $TIMEOUT_SECONDS ]; do
  response=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PORT 2>/dev/null || echo "000")
  
  if [ "$response" = "200" ]; then
    echo "✓ Server is ready and responding on port $PORT!" | tee -a /tmp/dev-server.log
    echo "Server URL: http://localhost:$PORT"
    
    # Keep container running and tail logs
    tail -f /tmp/dev-server.log &
    wait $DEV_PID
    exit 0
  fi
  
  # Check if process is still running
  if ! kill -0 $DEV_PID 2>/dev/null; then
    echo "ERROR: Dev server process died unexpectedly" | tee -a /tmp/dev-server.log
    echo "Last 50 lines of logs:"
    tail -n 50 /tmp/dev-server.log
    exit 1
  fi
  
  sleep 1
  counter=$((counter + 1))
  
  # Show progress every 5 seconds
  if [ $((counter % 5)) -eq 0 ]; then
    echo "Still waiting... (${counter}s elapsed)" | tee -a /tmp/dev-server.log
  fi
done

echo "ERROR: Server failed to start after ${TIMEOUT_SECONDS} seconds" | tee -a /tmp/dev-server.log
echo "Server logs:"
cat /tmp/dev-server.log
exit 1
