#!/bin/bash

# DeepL Translator Build and Launch Script
# This script builds and launches the DeepL Translator macOS app

set -e  # Exit on error
set -u  # Exit on undefined variable

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Project configuration
PROJECT_DIR="/Users/marvinbarsal/Desktop/Coding/DeeplTranslator"
PROJECT_NAME="DeeplTranslator"
SCHEME="DeeplTranslator"
CONFIGURATION="Debug"
BUILD_DIR="${PROJECT_DIR}/build"

# Function to print colored messages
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

# Function to check if xcodebuild is available
check_xcodebuild() {
    if ! command -v xcodebuild &> /dev/null; then
        print_error "xcodebuild not found in PATH"
        print_info "Please ensure Xcode Command Line Tools are installed:"
        print_info "  xcode-select --install"
        exit 1
    fi
    print_success "xcodebuild found: $(which xcodebuild)"
}

# Function to clean previous build if requested
clean_build() {
    if [ -d "${BUILD_DIR}" ]; then
        print_info "Cleaning previous build..."
        rm -rf "${BUILD_DIR}"
        print_success "Previous build cleaned"
    fi
}

# Function to build the project
build_project() {
    print_info "Starting build process..."
    print_info "Project: ${PROJECT_NAME}"
    print_info "Scheme: ${SCHEME}"
    print_info "Configuration: ${CONFIGURATION}"
    echo ""

    cd "${PROJECT_DIR}"

    # Clean extended attributes to prevent code signing issues
    print_info "Cleaning extended attributes..."
    xattr -cr . 2>/dev/null || true
    find . -name ".DS_Store" -delete 2>/dev/null || true

    # Build without code signing (to avoid extended attribute issues)
    print_info "Building without code signing..."
    if xcodebuild \
        -project "${PROJECT_DIR}/${PROJECT_NAME}.xcodeproj" \
        -scheme "${SCHEME}" \
        -configuration "${CONFIGURATION}" \
        -derivedDataPath "${BUILD_DIR}" \
        CODE_SIGN_IDENTITY="" \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGN_ENTITLEMENTS="" \
        CODE_SIGNING_ALLOWED=NO \
        build; then
        print_success "Build completed successfully!"

        # Clean extended attributes from built app
        print_info "Cleaning built app attributes..."
        find "${BUILD_DIR}" -print0 2>/dev/null | xargs -0 xattr -c 2>/dev/null || true

        # Sign the app manually with ad-hoc signature
        print_info "Signing app..."
        if codesign --force --deep --sign - "${BUILD_DIR}/Build/Products/${CONFIGURATION}/${PROJECT_NAME}.app"; then
            print_success "App signed successfully!"
            return 0
        else
            print_error "Code signing failed!"
            exit 1
        fi
    else
        print_error "Build failed!"
        exit 1
    fi
}

# Function to find the built app
find_app() {
    local app_path="${BUILD_DIR}/Build/Products/${CONFIGURATION}/${PROJECT_NAME}.app"

    if [ -d "${app_path}" ]; then
        echo "${app_path}"
        return 0
    else
        print_error "App not found at expected location: ${app_path}"
        print_info "Searching for app in build directory..."

        local found_app=$(find "${BUILD_DIR}" -name "${PROJECT_NAME}.app" -type d | head -1)
        if [ -n "${found_app}" ]; then
            print_warning "Found app at alternate location: ${found_app}"
            echo "${found_app}"
            return 0
        else
            print_error "Could not find ${PROJECT_NAME}.app in build directory"
            return 1
        fi
    fi
}

# Function to launch the app
launch_app() {
    local app_path="$1"

    print_info "Launching ${PROJECT_NAME}..."

    if open "${app_path}"; then
        print_success "${PROJECT_NAME} launched successfully!"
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
    print_info "========================================"
    echo ""

    # Check for clean flag
    if [ "${1:-}" = "--clean" ] || [ "${1:-}" = "-c" ]; then
        clean_build
        echo ""
    fi

    # Check prerequisites
    check_xcodebuild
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

# Handle script errors
trap 'print_error "Script failed at line $LINENO"' ERR

# Run main function with all arguments
main "$@"
