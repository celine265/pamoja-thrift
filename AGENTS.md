# AGENTS.md - Development Guidelines for mituyo_app2

## Project Overview
- **Project Type**: Flutter Mobile Application
- **Dart SDK**: ^3.9.2
- **Target Platforms**: Android, iOS, Web, Windows, macOS, Linux

---

## Build, Lint, and Test Commands

### Development
```bash
# Run the app in debug mode
flutter run

# Run on a specific device
flutter run -d <device_id>

# Hot reload (press 'r' in terminal after running)
```

### Building
```bash
# Build for Android APK (debug)
flutter build apk

# Build for Android APK (release)
flutter build apk --release

# Build for iOS (requires macOS)
flutter build ios

# Build for web
flutter build web

# Build for Windows
flutter build windows

# Build for macOS
flutter build macos

# Build for Linux
flutter build linux
```

### Linting & Analysis
```bash
# Run static analysis (linting)
flutter analyze

# Run with specific options
flutter analyze --no-fatal-infos
flutter analyze --no-fatal-warnings
```

### Testing
```bash
# Run all tests
flutter test

# Run a single test file
flutter test test/widget_test.dart

# Run tests matching a specific name (regex)
flutter test --name "Counter increments"

# Run tests in a specific directory
flutter test test/unit/

# Run tests with coverage (requires coverage package)
flutter test --coverage
```

---

## Code Style Guidelines

### General Principles
- Follow Flutter's official style guide: https://dart.dev/guides/language/effective-dart
- Use `flutter_lints` package (version ^5.0.0) - included via `analysis_options.yaml`
- Run `flutter analyze` before committing to catch issues

### Formatting
- Use 2 spaces for indentation (no tabs)
- Use trailing commas in collections for better diffs
- Maximum line length: 80 characters (recommended, not enforced)
- Use `dart format` to auto-format code:
  ```bash
  dart format .
  dart format lib/main.dart
  ```

### Imports
- Use package imports: `import 'package:flutter/material.dart';`
- Use relative imports for internal files when appropriate
- Group imports in this order:
  1. Dart SDK imports
  2. Flutter/Framework imports
  3. External package imports
  4. Internal project imports
- Use `show` and `hide` to import only what's needed

### Naming Conventions
- **Classes, Enums, Extensions**: `PascalCase` (e.g., `MyHomePage`, `AppConstants`)
- **Functions, Variables, Parameters**: `camelCase` (e.g., `incrementCounter`, `userName`)
- **Private members**: Prefix with underscore `_` (e.g., `_counter`, `_fetchData()`)
- **Constants**: `kCamelCase` with `k` prefix (e.g., `kDefaultTimeout`)
- **File names**: `snake_case` (e.g., `home_page.dart`, `user_service.dart`)
- **Widget state classes**: Prefix with underscore and add `State` suffix (e.g., `_MyHomePageState`)

### Types
- Always specify return types for functions
- Use type inference (`var`) when type is obvious
- Prefer `final` over `var` for immutable variables
- Use `const` constructors wherever possible
- Avoid `dynamic` unless absolutely necessary

### Widgets
- Use `const` constructors for stateless widgets
- Pass `super.key` to StatelessWidget/StatefulWidget
- Extract widgets into separate widgets for reusability
- Use meaningful widget names (e.g., `UserAvatar` not `Widget1`)

### State Management
- Use `setState` for local widget state
- Consider Provider/RiverPod/Bloc for complex state
- Keep business logic out of build methods

### Error Handling
- Use try-catch for async operations
- Handle null safety explicitly (use `?`, `!`, `??` operators)
- Provide meaningful error messages in exceptions

### Documentation
- Use `///` for documentation comments on public APIs
- Document complex algorithms or business logic
- Keep comments up-to-date with code changes

---

## Project Structure

```
lib/
├── main.dart                 # App entry point
├── app.dart                  # App configuration
├── screens/                  # Screen widgets
├── widgets/                  # Reusable widgets
├── models/                   # Data models
├── services/                 # Business logic services
├── repositories/             # Data access layer
├── providers/                # State management
└── utils/                    # Utility functions
test/
├── unit/                     # Unit tests
├── widget/                   # Widget tests
└── integration/              # Integration tests
```

---

## Testing Guidelines

- Write unit tests for business logic
- Write widget tests for UI components
- Follow naming: `<feature>_test.dart`
- Use `testWidgets` for widget tests
- Use `expect` from flutter_test for assertions

---

## Common Issues

- **Build failures**: Run `flutter clean` then `flutter pub get`
- **Dependency conflicts**: Run `flutter pub upgrade`
- **Analyzer errors**: Run `flutter analyze` to see details

---

## Additional Resources

- Flutter Documentation: https://flutter.dev/docs
- Dart Language Tour: https://dart.dev/guides/language
- Effective Dart: https://dart.dev/guides/language/effective-dart
