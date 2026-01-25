#!/bin/bash

# QNAP Connectivity Test
# Tests all prerequisites before deployment of this Moodle stack.

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test results
TESTS_PASSED=0
TESTS_TOTAL=0

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
    TESTS_PASSED=$((TESTS_PASSED + 1))
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_test() {
    echo -e "${BLUE}[TEST]${NC} $1"
    TESTS_TOTAL=$((TESTS_TOTAL + 1))
}

# Load configuration from environment or local file
load_config() {
    # Load KEY=VALUE files without clobbering already-exported env vars.
    load_env_file_preserve() {
        local file="$1"
        while IFS= read -r line || [[ -n "$line" ]]; do
            # Trim leading whitespace.
            line="${line#"${line%%[![:space:]]*}"}"
            [[ -z "$line" || "$line" == \#* ]] && continue
            if [[ "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
                local key="${BASH_REMATCH[1]}"
                local val="${BASH_REMATCH[2]}"
                if [[ -n "${!key:-}" ]]; then
                    continue
                fi
                export "${key}=${val}"
            fi
        done < "$file"
    }

    # Prefer repo .env (used by Makefile/docker compose) and allow an optional
    # .qnap-deploy.env file for per-machine secrets.
    [[ -f ".env" ]] && load_env_file_preserve ".env"
    [[ -f ".qnap-deploy.env" ]] && load_env_file_preserve ".qnap-deploy.env"

    # Check if required variables are set
    if [[ -z "${QNAP_IP:-}" ]]; then
        log_error "QNAP_IP environment variable is not set"
        log_info "Please set it with: export QNAP_IP='your-qnap-ip'"
        log_info "Or add it to .env or .qnap-deploy.env"
        exit 1
    fi

    if [[ -z "${QNAP_USER:-}" ]]; then
        log_error "QNAP_USER environment variable is not set"
        log_info "Please set it with: export QNAP_USER='your-username'"
        log_info "Or add it to .env or .qnap-deploy.env"
        exit 1
    fi
}

# Test local prerequisites
test_local_prerequisites() {
    log_info "Testing local prerequisites..."

    # Test netcat (used for port checks)
    log_test "nc availability"
    if command -v nc &> /dev/null; then
        log_success "nc is available"
    else
        log_warning "nc not found; port checks may fail"
    fi

    # Test SSH client
    log_test "SSH client availability"
    if command -v ssh &> /dev/null; then
        log_success "SSH client is available"
    else
        log_error "SSH client is not available"
        exit 1
    fi

    # Test network connectivity to QNAP
    log_test "Network connectivity to QNAP"
    if ping -c 3 -W 5 ${QNAP_IP} &> /dev/null; then
        log_success "Network connectivity to ${QNAP_IP} is working"
    else
        log_error "Cannot reach ${QNAP_IP}. Check network connectivity."
        exit 1
    fi

    # Test required ports
    log_test "Port 22 (SSH) availability"
    if nc -z -w5 ${QNAP_IP} 22 &> /dev/null; then
        log_success "SSH port (22) is open on QNAP"
    else
        log_error "SSH port (22) is not accessible on QNAP"
        log_info "Make sure SSH is enabled in QNAP Control Panel > Network & File Services > Telnet/SSH"
        exit 1
    fi

    # Test target port (should be free unless updating an existing deployment)
    local target_port="${MOODLE_HTTP_PORT:-8088}"
    log_test "Port ${target_port} availability"
    if command -v nc &> /dev/null && nc -z -w5 ${QNAP_IP} "${target_port}" &> /dev/null; then
        log_warning "Port ${target_port} is already in use on QNAP"
        log_info "This might be okay if you're updating an existing deployment"
    else
        log_success "Port ${target_port} is available on QNAP"
    fi
}

# Test SSH access
test_ssh_access() {
    log_info "Testing SSH access to QNAP..."

    # Resolve which SSH private key to use.
    SSH_KEY_FILE="${QNAP_SSH_KEY:-}"
    if [[ "$SSH_KEY_FILE" == "~/"* ]]; then
        SSH_KEY_FILE="${HOME}/${SSH_KEY_FILE:2}"
    fi
    if [[ -z "$SSH_KEY_FILE" ]]; then
        for key_name in qnap_key id_rsa; do
            if [[ -f ~/.ssh/${key_name} ]]; then
                SSH_KEY_FILE=~/.ssh/${key_name}
                break
            fi
        done
    fi

    if [[ -z "$SSH_KEY_FILE" || ! -f "$SSH_KEY_FILE" ]]; then
        log_error "No SSH key found. Set QNAP_SSH_KEY or place a key at ~/.ssh/qnap_key"
        exit 1
    fi

    log_test "SSH key authentication"
    if ssh -o ConnectTimeout=10 -o BatchMode=yes -i "$SSH_KEY_FILE" ${QNAP_USER}@${QNAP_IP} "echo 'SSH key auth successful'" &>/dev/null; then
        log_success "SSH key authentication is working"
    else
        log_error "SSH authentication failed (key: $SSH_KEY_FILE)"
        exit 1
    fi
}

# Test QNAP system
test_qnap_system() {
    log_info "Testing QNAP system..."
    local ssh_opts=(-o ConnectTimeout=10 -o BatchMode=yes -i "$SSH_KEY_FILE")
    local docker_bin="${QNAP_DOCKER_BIN:-/share/CACHEDEV1_DATA/.qpkg/container-station/bin/docker}"
    local project_dir="${QNAP_PROJECT_DIR:-/share/CACHEDEV1_DATA/mymoodle}"

    # Test basic commands
    log_test "Basic QNAP system access"
    if ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "uname -a" &>/dev/null; then
        log_success "Basic system access is working"
    else
        log_error "Cannot execute basic commands on QNAP"
        exit 1
    fi

    # Test Docker availability
    log_test "Docker availability on QNAP"
    if ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "test -x '$docker_bin'" &>/dev/null; then
        log_success "Docker is available on QNAP (${docker_bin})"
    else
        log_error "Docker binary not found on QNAP at: ${docker_bin}"
        log_info "If Container Station is installed, set QNAP_DOCKER_BIN accordingly"
        exit 1
    fi

    # Test Docker functionality
    log_test "Docker functionality on QNAP"
    if ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "${docker_bin} version" &>/dev/null; then
        log_success "Docker is working on QNAP"
    else
        log_error "Docker is not functioning properly on QNAP"
        log_info "Make sure Container Station is running"
        exit 1
    fi

    # Test docker-compose availability
    log_test "Docker Compose availability"
    if ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "${docker_bin} compose version" &>/dev/null; then
        log_success "Docker Compose (v2) is available"
    else
        log_error "Docker Compose (v2) is not available via '${docker_bin} compose'"
        exit 1
    fi

    # Test storage space (POSIX df output to avoid QNAP formatting quirks)
    log_test "Available storage space"
    AVAILABLE_KB=$(ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "df -Pk /share/CACHEDEV1_DATA | tail -1 | awk '{print \$4}'")
    AVAILABLE_MB=$((AVAILABLE_KB / 1024))
    log_info "Available storage: ${AVAILABLE_MB} MB"
    if [[ $AVAILABLE_MB -gt 1024 ]]; then  # More than 1GB
        log_success "Sufficient storage space available ($AVAILABLE_MB MB)"
    else
        log_warning "Limited storage space ($AVAILABLE_MB MB). Deployment might work but consider cleanup."
    fi

    # Test directory creation
    log_test "Directory creation permissions"
    if ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "mkdir -p '${project_dir}/.connectivity_test' && rmdir '${project_dir}/.connectivity_test'"; then
        log_success "Directory creation permissions are working"
    else
        log_error "Cannot create directories on QNAP storage"
        log_info "Check your user permissions on QNAP"
        exit 1
    fi
}

# Test deployment simulation
test_deployment_simulation() {
    log_info "Testing deployment simulation..."
    local ssh_opts=(-o ConnectTimeout=10 -o BatchMode=yes -i "$SSH_KEY_FILE")
    local docker_bin="${QNAP_DOCKER_BIN:-/share/CACHEDEV1_DATA/.qpkg/container-station/bin/docker}"

    # Test file transfer
    log_test "File transfer capability"
    echo "test file for connectivity check" > /tmp/qnap_test_file.txt
    if scp -o BatchMode=yes -o ConnectTimeout=10 -i "$SSH_KEY_FILE" /tmp/qnap_test_file.txt ${QNAP_USER}@${QNAP_IP}:/tmp/ &>/dev/null; then
        log_success "File transfer to QNAP is working"
        ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "rm -f /tmp/qnap_test_file.txt" &>/dev/null
    else
        log_error "File transfer to QNAP failed"
        exit 1
    fi
    rm -f /tmp/qnap_test_file.txt

    # Test Docker image operations
    log_test "Docker image operations"
    if ssh "${ssh_opts[@]}" ${QNAP_USER}@${QNAP_IP} "${docker_bin} pull alpine:latest && ${docker_bin} rmi alpine:latest" &>/dev/null; then
        log_success "Docker image operations are working"
    else
        log_warning "Docker image operations may be slow or have issues"
        log_info "This might be okay for deployment but could be slower"
    fi
}

# Show summary
show_summary() {
    echo ""
    echo "========================================"
    echo "🧪 CONNECTIVITY TEST SUMMARY"
    echo "========================================"

    SUCCESS_RATE=$((TESTS_PASSED * 100 / TESTS_TOTAL))

    if [[ $SUCCESS_RATE -eq 100 ]]; then
        echo -e "${GREEN}✅ ALL TESTS PASSED ($TESTS_PASSED/$TESTS_TOTAL)${NC}"
        echo ""
        echo "🎉 Your system is ready for deployment!"
        echo "Run:"
        echo "  make deploy"
        echo "  # or: ./scripts/deploy/deploy-to-qnap.sh"
    elif [[ $SUCCESS_RATE -ge 75 ]]; then
        echo -e "${YELLOW}⚠️ MOST TESTS PASSED ($TESTS_PASSED/$TESTS_TOTAL)${NC}"
        echo ""
        echo "Your system should work for deployment, but check the warnings above."
    else
        echo -e "${RED}❌ MANY TESTS FAILED ($TESTS_PASSED/$TESTS_TOTAL)${NC}"
        echo ""
        echo "Please resolve the issues above before attempting deployment."
        exit 1
    fi

    echo ""
    echo "Test Details:"
    echo "  QNAP IP: ${QNAP_IP}"
    echo "  QNAP User: ${QNAP_USER}"
    echo "  Target Port: ${MOODLE_HTTP_PORT:-8088} (Moodle HTTP)"
    echo "  Project Dir: ${QNAP_PROJECT_DIR:-/share/CACHEDEV1_DATA/mymoodle}"
}

# Main test function
main() {
    echo "🧪 QNAP Connectivity Test"
    echo "====================================="
    echo ""

    load_config
    test_local_prerequisites
    echo ""
    test_ssh_access
    echo ""
    test_qnap_system
    echo ""
    test_deployment_simulation
    echo ""
    show_summary
}

# Run main function
main "$@"
