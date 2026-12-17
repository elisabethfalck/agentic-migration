# [Choice] Python version: 3.11, 3.10, 3.9
FROM mcr.microsoft.com/devcontainers/python:3.11-bookworm

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    git \
    build-essential \
    libpq-dev \
    pkg-config \
    wget \
    unixodbc \
    unixodbc-dev \
    gnupg \
    freetds-dev \
    freetds-bin \
 && rm -rf /var/lib/apt/lists/*

# Install Microsoft ODBC Driver 18 for SQL Server (Debian 12 repo, correct GPG setup)
RUN curl -fsSL https://packages.microsoft.com/keys/microsoft.asc \
      | gpg --dearmor \
      | tee /usr/share/keyrings/microsoft-prod.gpg > /dev/null && \
    echo "deb [arch=amd64,arm64,armhf signed-by=/usr/share/keyrings/microsoft-prod.gpg] https://packages.microsoft.com/debian/12/prod bookworm main" \
      | tee /etc/apt/sources.list.d/mssql-release.list && \
    apt-get update && \
    ACCEPT_EULA=Y apt-get install -y msodbcsql18 unixodbc unixodbc-dev && \
    rm -rf /var/lib/apt/lists/*

# Install Azure CLI
RUN curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Install Node.js 20
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - && \
    apt-get install -y nodejs && \
    rm -rf /var/lib/apt/lists/*

# Install profile switching script (as root)
COPY .devcontainer/switch-profile.sh /usr/local/bin/switch-profile
RUN sed -i 's/\r$//' /usr/local/bin/switch-profile && \
    chmod 755 /usr/local/bin/switch-profile

# Install Python packages
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir dbt-fabric sqlfluff pre-commit pyodbc azure-identity pyyaml


# Switch back to vscode user
USER vscode

# Autoload dbt environment variables in every Bash shell
RUN printf '\n# ─── Auto-load dbt env ───────────────────────────────\n'\
'if [[ -f /home/vscode/.dbt/.env ]]; then\n'\
'  set -a\n'\
'  source /home/vscode/.dbt/.env\n'\
'  set +a\n'\
'fi\n' >> /home/vscode/.bashrc

# Set working directory (align with VS Code Dev Containers standard)
WORKDIR /workspaces

# Create .ssh directory for key-based authentication (if needed)
RUN mkdir -p /home/vscode/.ssh && chown vscode:vscode /home/vscode/.ssh && chmod 700 /home/vscode/.ssh

# Verify installations
RUN echo "=== DBT Development Environment ===" && \
    echo "DBT Version: $(dbt --version | head -1 || true)" && \
    echo "SQLFluff: $(sqlfluff --version || true)" && \
    echo "Poetry: $(poetry --version || echo 'not installed')" && \
    echo "UV: $(uv --version || echo 'not installed')" && \
    echo "Python: $(python --version)" && \
    echo "Azure CLI: $(az --version | head -1 || true)" && \
    echo "================================="
