#!/bin/bash
set -e # Exit immediately if any command exits with a non-zero status

# --- Configuration Variables ---
QL_REPO="https://github.com/lballabio/QuantLib.git"
QL_DIR="QuantLib"
INSTALL_BASE="$PWD/QuantLib/install" # Absolute path for installation
BOOST_ROOT="/opt/homebrew/include" # Default Homebrew include path on Apple Silicon
PROJECT_DIR="QuantLibProject"

# --- Output Colors (ANSI Escape Codes) ---
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color (reset)

echo -e "${BLUE}=== Starting QuantLib Setup for macOS ===${NC}"

# --- 1. Check Dependencies ---
echo -e "${BLUE}Checking dependencies...${NC}"

# 1.1 Check if Homebrew is installed (Required for auto-installation)
if ! command -v brew &> /dev/null; then
    echo "Error: Homebrew is not installed. Please install it first: https://brew.sh/"
    exit 1
fi

# 1.2 Check for CMake
if ! command -v cmake &> /dev/null; then
    echo "CMake not found. Installing via Homebrew..."
    brew install cmake
else
    echo "CMake is already installed."
fi

# 1.3 Check for Ninja (Build System)
if ! command -v ninja &> /dev/null; then
    echo "Ninja not found. Installing via Homebrew..."
    brew install ninja
else
    echo "Ninja is already installed."
fi

# 1.4 Check for Boost Libraries (Required by QuantLib)
if [ ! -d "$BOOST_ROOT/boost" ]; then
    echo "Boost headers not found at $BOOST_ROOT. Installing via Homebrew..."
    brew install boost
else
    echo "Boost libraries found."
fi

# --- 2. Clone or Update QuantLib Repository ---
if [ -d "$QL_DIR" ]; then
    echo -e "${GREEN}QuantLib directory exists. Pulling latest changes...${NC}"
    cd "$QL_DIR"
    git pull
    cd ..
else
    echo -e "${BLUE}Cloning QuantLib...${NC}"
    git clone "$QL_REPO" "$QL_DIR"
fi

# --- 3. Define Build Function ---
# This function handles the CMake configuration and Ninja build process.
build_quantlib() {
    local BUILD_TYPE=$1 # Argument 1: "Debug" or "Release"
    
    # Convert BUILD_TYPE to lowercase for folder naming (e.g., "Debug" -> "debug")
    # 'tr' is used for portable case conversion across different shell versions.
    local LOWER_BUILD_TYPE=$(echo "$BUILD_TYPE" | tr '[:upper:]' '[:lower:]')
    
    local BUILD_DIR="$QL_DIR/build_$LOWER_BUILD_TYPE"
    local INSTALL_DIR="$INSTALL_BASE/$BUILD_TYPE"

    echo -e "${BLUE}--- Building QuantLib [$BUILD_TYPE] using Ninja ---${NC}"
    
    # Create build directory (mkdir -p ensures no error if it exists)
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    # Configure the project with CMake
    # -G "Ninja": Use Ninja generator for faster builds
    # -DCMAKE_BUILD_TYPE: Sets optimization levels (O3 for Release, g for Debug)
    cmake -G "Ninja" \
          -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
          -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR" \
          -DCMAKE_CXX_STANDARD=20 \
          -DBOOST_ROOT="$BOOST_ROOT" \
          ..

    # Build the project using Ninja
    ninja

    # Install headers and libraries to the target directory
    ninja install
    
    # Return to the project root
    cd ../..
    echo -e "${GREEN}Successfully installed QuantLib [$BUILD_TYPE] to $INSTALL_DIR${NC}"
}

# --- 4. Execute Builds ---
build_quantlib "Debug"
build_quantlib "Release"

# --- 5. Create Test Project ---
echo -e "${BLUE}--- Setting up VS Code Test Project ---${NC}"

mkdir -p "$PROJECT_DIR/.vscode"

# 5.1 Create main.cpp
cat > "$PROJECT_DIR/main.cpp" << 'EOF'
#include <ql/quantlib.hpp>
#include <iostream>

int main() {
    try {
        QuantLib::Date today = QuantLib::Date::todaysDate();
        std::cout << "Today's date is: " << today << std::endl;
        
        QuantLib::Calendar calendar = QuantLib::TARGET();
        QuantLib::Date settlementDate = calendar.advance(today, 2, QuantLib::Days);
        std::cout << "Settlement date (T+2) is: " << settlementDate << std::endl;

        #ifdef DEBUG
        std::cout << "[INFO] Running in DEBUG mode" << std::endl;
        #else
        std::cout << "[INFO] Running in RELEASE mode" << std::endl;
        #endif

    } catch (std::exception& e) {
        std::cerr << "Error: " << e.what() << std::endl;
        return 1;
    } catch (...) {
        std::cerr << "Unknown error" << std::endl;
        return 1;
    }
    return 0;
}
EOF

# 5.2 Create c_cpp_properties.json
cat > "$PROJECT_DIR/.vscode/c_cpp_properties.json" << 'EOF'
{
    // The configurations array allows you to define multiple setups (e.g., Mac, Linux, Windows).
    // VS Code uses the right one automatically based on your operating system.
    "configurations": [
        {
            // 1. Name of the Configuration:
            // This is the name shown in the bottom-right corner of the VS Code status bar.
            "name": "QuantLib Project",

            // 2. Include Path:
            // This is the most critical setting for the editor. It tells IntelliSense where to look for header files.
            // When you type "#include <ql/...>", IntelliSense searches these folders in order.
            "includePath": [
                "${workspaceFolder}/**", // Search recursively (**) through your current project folder.
                
                // Path to the installed QuantLib headers. 
                // ${workspaceFolder}/.. moves up to the parent directory, then into QuantLib.
                "${workspaceFolder}/../QuantLib/install/Debug/include", 
                
                "/opt/homebrew/include" // Path to the standard Homebrew folder (where Boost is installed).
            ],

            // 3. Compiler Path:
            // Tells VS Code which compiler you are using so it can emulate its built-in behaviors.
            "compilerPath": "/usr/bin/clang++",

            // 4. C Language Standard:
            // Specifies the version of C to use for IntelliSense highlighting in .c files.
            "cStandard": "c17",

            // 5. C++ Language Standard:
            // Specifies the version of C++ to use for .cpp files. 
            // Setting this to "c++20" enables highlighting for modern features like concepts.
            "cppStandard": "c++20",

            // 6. IntelliSense Mode:
            // Helps VS Code understand system-specific architecture (e.g., pointer sizes).
            // "macos-clang-arm64" is optimized for Apple Silicon (M1/M2/M3) Macs.
            "intelliSenseMode": "macos-clang-arm64"
        }
    ],
    // Configuration file version (managed by the C/C++ extension).
    "version": 4
}
EOF

# 5.3 Create tasks.json
cat > "$PROJECT_DIR/.vscode/tasks.json" << 'EOF'
{
    // Specifies the version format of this tasks.json file.
    "version": "2.0.0",
    // A list of runnable build tasks.
    "tasks": [
        {
            // --- DEBUG BUILD TASK ---
            "type": "cppbuild", // Identifies this as a C++ build task for VS Code.
            "label": "Build with QuantLib (Debug)", // The name you see in the Command Palette (Cmd+Shift+B).
            "command": "/usr/bin/clang++", // The compiler program to execute.
            "args": [ // An array of command-line arguments passed to the compiler.
                // --- Basic Compiler Settings ---
                "-std=c++20", // Use the modern C++20 language standard.
                "-fcolor-diagnostics", // Enables colors in the terminal output (e.g., red for errors).
                "-fansi-escape-codes", // Helps with special character formatting in the terminal.
                
                // --- Debug-Specific Flags ---
                "-g", // Generate Debug Symbols. Creates the .dSYM file needed for debugging.
                "-DDEBUG", // Defines the 'DEBUG' macro. You can use #ifdef DEBUG in your code.

                // --- Header Search Paths (-I for 'Include') ---
                // Tells the compiler where to find #include <...> files.
                "-I${workspaceFolder}/../QuantLib/install/Debug/include", // Path to the QuantLib headers.
                "-I/opt/homebrew/include", // Path to the Boost library headers.

                // --- Library Linker Paths (-L for 'Library Path', -l for 'library') ---
                // Tells the compiler which pre-built code to link against.
                "-L${workspaceFolder}/../QuantLib/install/Debug/lib", // Look for library files in this folder.
                "-lQuantLib", // Link against the 'libQuantLib.dylib' file.

                // --- Runtime Path (macOS Specific) ---
                // This "bakes" the library path into your app so it knows where to find
                // libQuantLib.dylib when you run the executable directly.
                "-Wl,-rpath,${workspaceFolder}/../QuantLib/install/Debug/lib",

                // --- Input and Output Files ---
                "${file}", // The input file (e.g., main.cpp).
                "-o", // Flag indicating the next argument is the output file name.
                "${fileDirname}/${fileBasenameNoExtension}_debug" // The output executable name (e.g., main_debug).
            ],
            "options": {
                // Sets the "Current Working Directory" for the build command itself.
                "cwd": "${fileDirname}"
            },
            // Helps VS Code parse compiler errors and highlight them in your code.
            "problemMatcher": [
                "$gcc"
            ],
            // Defines this task as a "build" task in VS Code.
            "group": {
                "kind": "build",
                // Makes this the default task when you press Cmd+Shift+B.
                "isDefault": true
            },
            "detail": "Builds active file against QuantLib Debug libraries"
        },
        {
            // --- RELEASE BUILD TASK ---
            "type": "cppbuild",
            "label": "Build with QuantLib (Release)",
            "command": "/usr/bin/clang++",
            "args": [
                "-std=c++20",
                "-fcolor-diagnostics",
                "-fansi-escape-codes",

                // --- Release-Specific Flags ---
                "-O3", // LEVEL 3 OPTIMIZATION. Tells the compiler to make the code as fast as possible.
                "-DNDEBUG", // "No Debug". Disables asserts and other debug checks inside QuantLib.
                // Note: There is no "-g" flag here, so no debug symbols (.dSYM) are created.

                "-I${workspaceFolder}/../QuantLib/install/Release/include",
                "-I/opt/homebrew/include",
                "-L${workspaceFolder}/../QuantLib/install/Release/lib",
                "-lQuantLib",
                "-Wl,-rpath,${workspaceFolder}/../QuantLib/install/Release/lib",
                "${file}",
                "-o",
                "${fileDirname}/${fileBasenameNoExtension}_release"
            ],
            "options": {
                "cwd": "${fileDirname}"
            },
            "problemMatcher": [
                "$gcc"
            ],
            "group": {
                "kind": "build",
                "isDefault": false
            },
            "detail": "Builds active file against QuantLib Release libraries"
        }
    ]
}
EOF

# 5.4 Create launch.json
cat > "$PROJECT_DIR/.vscode/launch.json" << 'EOF'
{
    // This is the version format for the launch.json file, managed by VS Code.
    "version": "0.2.0",
    // An array of different ways you can run or debug your application.
    "configurations": [
        {
            // 1. Name in the Sidebar: The label you see in the Run & Debug dropdown menu.
            "name": "Run Debug Version",
            
            // 2. Debugger Type: Specifies which extension handles this session.
            // "lldb" = The "CodeLLDB" extension (native, fast, recommended for macOS).
            "type": "lldb",
            
            // 3. Request Type:
            // "launch" = Start the program from scratch.
            // "attach" = Connect to a program that is already running.
            "request": "launch",
            
            // 4. Executable Path: The exact path to the binary you want to debug.
            //    - ${fileDirname} = The folder of the currently open file (e.g., .../QuantLibProject).
            //    - ${fileBasenameNoExtension} = "main" (if you are editing main.cpp).
            //    - _debug = The suffix we added in tasks.json.
            "program": "${fileDirname}/${fileBasenameNoExtension}_debug",
            
            // 5. Working Directory: Sets the "Current Working Directory" when your program runs.
            // If your code tries to open a file like "data.csv", it will look here.
            "cwd": "${fileDirname}",
            
            // 6. Build Before Running: Crucial! This tells VS Code to run a task from tasks.json first.
            // This ensures you are always debugging the latest version of your code.
            "preLaunchTask": "Build with QuantLib (Debug)"
        },
        {
            // The second configuration is identical, but for Release mode.
            "name": "Run Release Version",
            "type": "lldb",
            "request": "launch",
            // Points to the release binary created by the Release build task.
            "program": "${fileDirname}/${fileBasenameNoExtension}_release",
            "cwd": "${fileDirname}",
            // Triggers the Release build task (with -O3 optimization).
            "preLaunchTask": "Build with QuantLib (Release)"
        }
    ]
}
EOF

echo -e "${GREEN}=== Setup Complete ===${NC}"
echo "Debug libs:   $INSTALL_BASE/Debug/lib"
echo "Release libs: $INSTALL_BASE/Release/lib"
echo "Test Project: $PWD/$PROJECT_DIR"
echo ""
echo "To start coding:"
echo "cd $PROJECT_DIR && code ."