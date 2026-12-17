name: Bug report
description: Report a bug or compatibility issue in VODKA Launcher
title: "[Bug]: "
labels: ["bug"]
body:
  - type: textarea
    id: summary
    attributes:
      label: What happened?
      description: Clear description of the bug or unexpected diagnostic/launch behavior.
    validations:
      required: true
  - type: input
    id: macos
    attributes:
      label: macOS & Hardware
      placeholder: "e.g. macOS 27.2.1, Apple M5 Pro 48 GB"
    validations:
      required: true
  - type: input
    id: runtime
    attributes:
      label: CrossOver & GPTK Version
      placeholder: "e.g. CrossOver 26.3 + D3DMetal 4.0b3"
  - type: textarea
    id: logs
    attributes:
      label: Console Output / Logs
      render: text
