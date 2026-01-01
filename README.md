# quant-dev-setup

A collection of scripts and configurations to set up quantitative finance development environments.

## Available Libraries

### QuantLib
*   **Location:** `quantlib/`
*   **Script:** `setup_quantlib.sh`
*   **Description:** Automates the installation of Boost, CMake, and Ninja (via Homebrew), and builds QuantLib from the official GitHub repository.
*   **System Requirements:** macOS (Apple Silicon only).
*   **Features:**
    *   Installs dependencies automatically.
    *   Builds QuantLib (Debug & Release).
    *   Generates a ready-to-use VS Code project (`.vscode/` config included).
