# apply-step5a.ps1 - ESLint setup and first lint run (run from the smokehouse-pantry folder)
$utf8 = New-Object System.Text.UTF8Encoding($false)

# 1. package.json (only created if missing) + ES module mode + lint script
if (-not (Test-Path "$PWD\package.json")) { npm init -y | Out-Null }
npm pkg set type=module
npm pkg set scripts.lint="eslint js"

# 2. Install ESLint (dev dependency only)
npm install --save-dev eslint @eslint/js globals

# 3. eslint.config.js
$config = @'
import js from '@eslint/js';
import globals from 'globals';

export default [
  js.configs.recommended, // ESLint's built-in recommended rules
  {
    files: ['**/*.mjs'],
    languageOptions: {
      ecmaVersion: 'latest',
      sourceType: 'module',
      globals: { ...globals.browser } // document, window, localStorage, fetch...
    },
    rules: {
      'no-unused-vars': 'warn',
      'no-var': 'error',
      'prefer-const': 'warn',
      eqeqeq: 'error'
    }
  }
];
'@
[IO.File]::WriteAllText("$PWD\eslint.config.js", $config, $utf8)

# 4. .gitignore so node_modules is never committed
$ignorePath = "$PWD\.gitignore"
if (-not (Test-Path $ignorePath) -or -not (([IO.File]::ReadAllText($ignorePath)).Contains("node_modules"))) {
  Add-Content -Path $ignorePath -Value "node_modules/"
}

# 5. Run ESLint on every file in js/
Write-Host ""
Write-Host "---- ESLint results ----"
npx eslint js
if ($LASTEXITCODE -eq 0) { Write-Host "ESLint: no problems found" -ForegroundColor Green }
