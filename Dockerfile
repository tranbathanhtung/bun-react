FROM oven/bun:latest AS base

# Install system dependencies (git, ripgrep, lsof, curl)
RUN apt-get update && apt-get install -y \
    curl \
    git \
    ripgrep \
    lsof \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Confirm installations
RUN bun --version && git --version

# Install Nothinq Agent globally using Bun
RUN bun install -g @nothinq/agent@latest

WORKDIR /home/user

RUN git clone https://github.com/nothinq-ai/bun-starter.git workspace
RUN cd workspace && rm -rf .git
RUN cd workspace && bun install

# Copy entrypoint script
COPY start-command.sh /start-command.sh
RUN chmod +x /start-command.sh

# Set environment variables
ENV PORT=3000
ENV TIMEOUT_MS=60000
ENV WORKSPACE_DIR=/home/user/workspace

# Expose the dev server port
EXPOSE 3000

# Set entrypoint
ENTRYPOINT ["/start-command.sh"]
