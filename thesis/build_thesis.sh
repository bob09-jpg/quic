#!/bin/bash
# Build script for thesis with nomenclature

cd "$(dirname "$0")"

echo "🔨 First XeLaTeX compilation..."
xelatex -interaction=nonstopmode THESIS.tex

echo "📚 Generating nomenclature..."
makeindex THESIS.nlo -s nomencl.ist -o THESIS.nls

echo "📖 Generating bibliography..."
biber THESIS

echo "🔨 Second XeLaTeX compilation..."
xelatex -interaction=nonstopmode THESIS.tex

echo "🔨 Third XeLaTeX compilation (final)..."
xelatex -interaction=nonstopmode THESIS.tex

echo "✅ Build complete! Check THESIS.pdf"
