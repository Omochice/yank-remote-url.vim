split("\n") as $lines
| {
    key: "themis_\($editor)",
    name: "Test results (\($editor))",
    metrics: [
      { key: "passes", name: "Passes", value: ($lines | map(select(test("^ok "))) | length) },
      { key: "fails", name: "Fails", value: ($lines | map(select(test("^not ok "))) | length) }
    ]
  }
