# DeepL Translator Build Scripts

This directory contains two shell scripts for building and launching the DeepL Translator macOS app.

## Scripts Overview

### 1. `run.sh` - Standard Build Script
The main script for building and launching the app with clean, easy-to-read output.

**Usage:**
```bash
./run.sh              # Build and launch the app
./run.sh --clean      # Clean previous build, then build and launch
./run.sh -c           # Same as --clean (shorthand)
```

**Features:**
- Color-coded output (info, success, warnings, errors)
- Automatic detection of xcodebuild
- Smart app location finder
- Proper error handling with exit codes
- Clean progress messages

### 2. `run-debug.sh` - Debug Build Script
A verbose version that shows detailed information about the build process.

**Usage:**
```bash
./run-debug.sh        # Build with verbose output
./run-debug.sh --clean # Clean build with verbose output
```

**Features:**
- All features from run.sh
- Verbose xcodebuild output
- Environment information dump
- Project structure validation
- Build log saved to `build.log`
- Process verification after launch
- Detailed debugging information

## Quick Start

1. **Make scripts executable** (already done):
   ```bash
   chmod +x run.sh run-debug.sh
   ```

2. **Run from VS Code terminal**:
   ```bash
   cd /Users/marvinbarsal/Desktop/Coding/DeeplTranslator
   ./run.sh
   ```

3. **If you encounter issues**:
   ```bash
   ./run-debug.sh
   ```
   This will show detailed information and save a build log.

## Common Issues and Solutions

### Issue: "Build failed" error
**Cause:** Swift compilation errors in the code
**Solution:** The scripts are working correctly. You need to fix the Swift compilation errors first.

**Current compilation errors detected:**
- `AppState` missing `addMockAPIKey` method (in preview code)
- Invalid `return` statement in SwiftUI ViewBuilder

**To see full error details:**
```bash
./run-debug.sh 2>&1 | grep "error:" -A 3
```

### Issue: "xcodebuild not found"
**Cause:** Xcode Command Line Tools not installed
**Solution:**
```bash
xcode-select --install
```

### Issue: "Permission denied"
**Cause:** Scripts not executable
**Solution:**
```bash
chmod +x run.sh run-debug.sh
```

### Issue: App doesn't launch after build
**Cause:** Build succeeded but app location changed
**Solution:** The script automatically searches for the app. If this fails, check `run-debug.sh` output.

## Script Architecture

Both scripts follow this workflow:

1. **Environment Check**
   - Verify xcodebuild is available
   - Check project structure

2. **Clean (Optional)**
   - Remove previous build directory if `--clean` flag used

3. **Build**
   - Use xcodebuild with proper configuration
   - Release configuration for production
   - Custom build directory for isolation

4. **Locate App**
   - Check expected location first
   - Search build directory if not found
   - Report exact location

5. **Launch**
   - Use `open` command to launch app
   - Verify launch success

## Technical Details

### Build Configuration
- **Project:** DeeplTranslator.xcodeproj
- **Scheme:** DeeplTranslator
- **Configuration:** Release
- **Build Directory:** `./build`
- **App Location:** `./build/Build/Products/Release/DeeplTranslator.app`

### Exit Codes
- `0` - Success
- `1` - Build failed, xcodebuild not found, or app not found

### Color Codes
- **Blue** [INFO] - Informational messages
- **Green** [SUCCESS] - Successful operations
- **Yellow** [WARNING] - Warnings (non-fatal)
- **Red** [ERROR] - Errors (fatal)
- **Magenta** [DEBUG] - Debug information (debug script only)

## Troubleshooting

### To fix the current build errors:

1. **Remove or fix the `addMockAPIKey` calls in preview code:**

   Files affected:
   - `DeeplTranslator/Views/MainWindow/MainWindowView.swift` (lines 450, 460, 472)
   - `DeeplTranslator/Views/Onboarding/OnboardingView.swift` (line 456)
   - `DeeplTranslator/Views/Settings/APIKeyListView.swift` (lines 376, 388)
   - `DeeplTranslator/Views/Settings/SettingsView.swift` (line 309)

   **Option A:** Add the missing method to AppState
   **Option B:** Use a different method for preview data
   **Option C:** Remove the preview provider temporarily

2. **Fix the ViewBuilder return statement:**

   File: `DeeplTranslator/Views/Settings/SettingsView.swift` (line 319)

   Change:
   ```swift
   return SettingsView()
   ```
   To:
   ```swift
   SettingsView()
   ```

### Verify the fix:
```bash
./run.sh
```

If it still fails:
```bash
./run-debug.sh
```

## VS Code Integration

### Run from Integrated Terminal
1. Open VS Code terminal (Ctrl + `)
2. Navigate to project: `cd /Users/marvinbarsal/Desktop/Coding/DeeplTranslator`
3. Run script: `./run.sh`

### Create VS Code Task (Optional)

Add to `.vscode/tasks.json`:
```json
{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "Build and Run DeepL Translator",
      "type": "shell",
      "command": "${workspaceFolder}/run.sh",
      "problemMatcher": [],
      "group": {
        "kind": "build",
        "isDefault": true
      }
    },
    {
      "label": "Build and Run (Debug)",
      "type": "shell",
      "command": "${workspaceFolder}/run-debug.sh",
      "problemMatcher": []
    },
    {
      "label": "Clean Build",
      "type": "shell",
      "command": "${workspaceFolder}/run.sh --clean",
      "problemMatcher": []
    }
  ]
}
```

Then use:
- `Cmd+Shift+B` to run the default build task
- `Cmd+Shift+P` → "Tasks: Run Task" → Choose task

## Script Maintenance

### Modifying Build Configuration
Edit these variables in both scripts:
```bash
PROJECT_NAME="DeeplTranslator"
SCHEME="DeeplTranslator"
CONFIGURATION="Release"  # or "Debug"
```

### Changing Build Directory
```bash
BUILD_DIR="${PROJECT_DIR}/build"  # Modify this line
```

### Adding Custom Build Flags
Modify the xcodebuild command in the `build_project()` function:
```bash
xcodebuild \
    -project "${PROJECT_DIR}/${PROJECT_NAME}.xcodeproj" \
    -scheme "${SCHEME}" \
    -configuration "${CONFIGURATION}" \
    -derivedDataPath "${BUILD_DIR}" \
    YOUR_CUSTOM_FLAG \
    build
```

## Support

If you encounter issues not covered here:

1. Run the debug script: `./run-debug.sh`
2. Check the build log: `cat build.log`
3. Verify Xcode is properly installed: `xcodebuild -version`
4. Check project configuration: `xcodebuild -list -project DeeplTranslator.xcodeproj`

## Summary

✅ **Scripts are working correctly**
❌ **Swift code has compilation errors that need to be fixed**

The shell scripts successfully:
- Detect xcodebuild
- Validate project structure
- Execute build commands
- Handle errors properly
- Provide clear feedback

The build failure is due to Swift compilation errors in the source code, not script issues.
