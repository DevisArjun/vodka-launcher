## Summary
- Describe the changes in this pull request.

## Testing
- [ ] `SDKROOT="$(xcrun --sdk macosx --show-sdk-path)" swift test --disable-sandbox` passes
- [ ] `./build-app.sh` builds cleanly and `codesign --verify --deep --strict "build/VODKA Launcher.app"` passes
