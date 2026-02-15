#!/bin/bash

# DeepL Translator Build and Launch Script (DEBUG VERSION)
# This script builds and launches the DeepL Translator macOS app with verbose output

set -x  # Print all commands
set -e  # Exit on error
set -u  # Exit on undefined variable

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Project configuration
PROJECT_DIR="/Users/marvinbarsal/Desktop/Coding/DeeplTranslator"
PROJECT_NAME="DeeplTranslator"
SCHEME="DeeplTranslator"
CONFIGURATION="Release"
BUILD_DIR="${PROJECT_DIR}/build"

# Function to print colored messages
print_debug() {
    echo -e "${MAGENTA}[DEBUG]${NC} $1"
}

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Print environment information
print_env_info() {
    print_debug "========================================"
    print_debug "  Environment Information"
    print_debug "========================================"
    print_debug "Shell: $SHELL"
    print_debug "User: $USER"
    print_debug "Home: $HOME"
    print_debug "PWD: $PWD"
    print_debug "PATH: $PATH"
    print_debug ""
    print_debug "Xcode version:"
    xcodebuild -version || print_error "Failed to get Xcode version"
    print_debug ""
    print_debug "Available SDKs:"
    xcodebuild -showsdks || print_error "Failed to list SDKs"
    print_debug "========================================"
    echo ""
}

# Function to check if xcodebuild is available
check_xcodebuild() {
    print_debug "Checking for xcodebuild..."
    if ! command -v xcodebuild &> /dev/null; then
        print_error "xcodebuild not found in PATH"
        print_info "PATH contents:"
        echo "$PATH" | tr ':' '\n'
        print_info "Please ensure Xcode Command Line Tools are installed:"
        print_info "  xcode-select --install"
        exit 1
    fi
    print_success "xcodebuild found: $(which xcodebuild)"
}

# Function to check project structure
check_project_structure() {
    print_debug "Checking project structure..."
    print_debug "Project directory: ${PROJECT_DIR}"

    if [ ! -d "${PROJECT_DIR}" ]; then
        print_error "Project directory does not exist: ${PROJECT_DIR}"
        exit 1
    fi
    print_success "Project directory exists"

    print_debug "Listing project directory contents:"
    ls -la "${PROJECT_DIR}"
    echo ""

    local xcodeproj="${PROJECT_DIR}/${PROJECT_NAME}.xcodeproj"
    if [ ! -d "${xcodeproj}" ]; then
        print_error "Xcode project not found: ${xcodeproj}"
        exit 1
    fi
    print_success "Xcode project found: ${xcodeproj}"

    print_debug "Project information:"
    xcodebuild -list -project "${xcodeproj}"
    echo ""
}

# Function to clean previous build
clean_build() {
    if [ -d "${BUILD_DIR}" ]; then
        print_info "Cleaning previous build..."
        print_debug "Removing: ${BUILD_DIR}"
        rm -rf "${BUILD_DIR}"
        print_success "Previous build cleaned"
    else
        print_debug "No previous build to clean"
    fi
}

# Function to build the project
build_project() {
    print_info "Starting build process..."
    print_info "Project: ${PROJECT_NAME}"
    print_info "Scheme: ${SCHEME}"
    print_info "Configuration: ${CONFIGURATION}"
    print_info "Build Directory: ${BUILD_DIR}"
    echo ""

    print_debug "Changing to project directory: ${PROJECT_DIR}"
    cd "${PROJECT_DIR}"

    print_debug "Current directory: $(pwd)"
    echo ""

    print_info "Running xcodebuild with verbose output..."
    echo ""

    if xcodebuild \
        -project "${PROJECT_DIR}/${PROJECT_NAME}.xcodeproj" \
        -scheme "${SCHEME}" \
        -configuration "${CONFIGURATION}" \
        -derivedDataPath "${BUILD_DIR}" \
        -verbose \
        build 2>&1 | tee build.log; then
        print_success "Build completed successfully!"
        print_debug "Build log saved to: ${PROJECT_DIR}/build.log"
        return 0
    else
        print_error "Build failed!"
        print_error "Check build log for details: ${PROJECT_DIR}/build.log"
        exit 1
    fi
}

# Function to find the built app
find_app() {
    local app_path="${BUILD_DIR}/Build/Products/${CONFIGURATION}/${PROJECT_NAME}.app"

    print_debug "Expected app path: ${app_path}"

    if [ -d "${app_path}" ]; then
        print_success "App found at expected location"
        echo "${app_path}"
        return 0
    else
        print_warning "App not found at expected location"
        print_info "Searching for app in build directory..."
        print_debug "Searching in: ${BUILD_DIR}"

        print_debug "Build directory contents:"
        find "${BUILD_DIR}" -type d -maxdepth 3 2>/dev/null || true
        echo ""

        local found_app=$(find "${BUILD_DIR}" -name "${PROJECT_NAME}.app" -type d | head -1)
        if [ -n "${found_app}" ]; then
            print_warning "Found app at alternate location: ${found_app}"
            echo "${found_app}"
            return 0
        else
            print_error "Could not find ${PROJECT_NAME}.app in build directory"
            print_debug "All .app bundles in build directory:"
            find "${BUILD_DIR}" -name "*.app" -type d 2>/dev/null || print_debug "No .app bundles found"
            return 1
        fi
    fi
}

# Function to launch the app
launch_app() {
    local app_path="$1"

    print_info "Launching ${PROJECT_NAME}..."
    print_debug "App path: ${app_path}"

    print_debug "App bundle contents:"
    ls -la "${app_path}" || print_warning "Could not list app contents"
    echo ""

    if open "${app_path}"; then
        print_success "${PROJECT_NAME} launched successfully!"
        print_debug "Waiting for app to start..."
        sleep 2
        print_debug "Checking if app is running:"
        ps aux | grep -i "${PROJECT_NAME}" | grep -v grep || print_warning "Could not verify app process"
        return 0
    else
        print_error "Failed to launch app"
        return 1
    fi
}

# Main execution
main() {
    echo ""
    print_info "========================================"
    print_info "  DeepL Translator Build & Launch"
    print_info "  DEBUG MODE"
    print_info "========================================"
    echo ""

    # Print environment information
    print_env_info

    # Check for clean flag
    if [ "${1:-}" = "--clean" ] || [ "${1:-}" = "-c" ]; then
        clean_build
        echo ""
    fi

    # Check prerequisites
    check_xcodebuild
    echo ""

    # Check project structure
    check_project_structure
    echo ""

    # Build the project
    build_project
    echo ""

    # Find the app
    print_info "Locating built application..."
    local app_path
    if app_path=$(find_app); then
        print_success "App found: ${app_path}"
        echo ""

        # Launch the app
        launch_app "${app_path}"
    else
        exit 1
    fi

    echo ""
    print_success "========================================"
    print_success "  All operations completed!"
    print_success "========================================"
    echo ""
}

# Handle script errors with detailed information
trap 'print_error "Script failed at line $LINENO with exit code $?"' ERR

# Run main function with all arguments
main "$@"
