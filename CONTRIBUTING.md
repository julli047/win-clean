# Contributing

Contributions are welcome! Here's how to help:

## Development

1. Fork and clone the repo
2. Make your changes in a feature branch
3. Run `.\build.ps1` to validate syntax
4. Run tests: `Invoke-Pester -Path Tests`
5. Submit a PR

## Guidelines

- Use approved PowerShell verbs and `Verb-WDC*` naming
- Include comment-based help on all public functions
- Never delete before analysis — follow analyze-first philosophy
- Add Pester tests for new functionality
- Keep modules focused and single-purpose
- Keep commit messages clear and descriptive
