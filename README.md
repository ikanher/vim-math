# vim-math

LaTeX and Lean Unicode input for Vim and Neovim. The companion plugin for IRC
is [irssi-math](https://github.com/ikanher/irssi-math).

## Demo

![Vim renders LaTeX, Tab restores the source, and a second expression renders on the same line.](docs/vim-math.svg)

### Integral with limits

The quarter-circle integral combines limits, a square root, a power, and a
fraction in one expression.

![Vim converts the quarter-circle integral to Unicode.](docs/vim-math-integral.svg)

## Use

Type a LaTeX command or Lean shortcut in Insert mode and press Tab. To convert
a whole expression as you type, enclose it in `$$…$$`. The final `$` triggers
conversion, for example `$$\int_{0}^{1} x^2\,dx$$` becomes `∫₀¹ x² dx`.
Press Tab immediately after the closing `$$` to restore the exact LaTeX,
including the delimiters. You can mix literal and rendered expressions on
the same line.

| Input | Output |
| --- | --- |
| `\int_{0}^{1}` | ∫₀¹ |
| `\sum_{i=0}^{n}` | ∑ᵢ₌₀ⁿ |
| `\mathbb{R}` | ℝ |
| `\sqrt{\frac{1}{2}}` | √½ |
| `\hat{x}` | x̂ |
| `$x_{12}^2 + \alpha$` | x₁₂² + α |

Tab also expands a complete expression on one line enclosed in `$…$`,
`\(…\)`, or `$$…$$`. Set `let g:vim_math_auto_display = 0` before loading the
plugin to use Tab for every delimiter style. Use braces for scripts with
multiple characters.

LaTeX takes precedence for shared names. For example, `\int` inserts ∫.
`\lam`, `\->`, and the paired-bracket shortcut `\<>` still work. To prefer
Lean's value for shared standalone shortcuts, set `let g:vim_math_latex_first = 0`.

Unicode text has limited support for mathematical layout. Fractions without a
single Unicode glyph use a fraction slash. Unknown commands and scripts that
cannot be represented leave the expression in place. Tab falls through to the
editor's regular behavior, including Neovim's snippet navigation.

## Install

Add this folder with your plugin manager or symlink it into a native package
directory. Run the commands from the project checkout. For Vim, run:

~~~sh
mkdir -p ~/.vim/pack/local/start
ln -s "$PWD" ~/.vim/pack/local/start/vim-math
~~~

For Neovim, run:

~~~sh
vim_math_pack="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/pack/local/start"
mkdir -p "$vim_math_pack"
ln -s "$PWD" "$vim_math_pack/vim-math"
~~~

Restart the editor after installing. When you have a custom Insert-mode Tab
mapping, bind the plugin to a free key in your Vim or Neovim configuration.
You can also use this to choose a different key from the start.

~~~vim
let g:vim_math_map_tab = 0
imap <F6> <Plug>(VimMathExpand)
~~~

The included [abbreviations.json](abbreviations.json) is the table shipped by
[lean.nvim](https://github.com/Julian/lean.nvim/blob/527b47e8a2f61968e6af55ad4c5550e70e5b9555/vscode-lean/abbreviations.json).
It comes from the Lean 4 VS Code extension and is distributed under the
[Apache 2.0 license](LICENSE-lean-abbreviations).

[latex.json](latex.json) contains command mappings, accents, alphabets, and
scripts. The [table generator](tools/generate_latex_table.py) combines the
[unicode-math symbol definitions](https://github.com/latex3/unicode-math/blob/50b5278e9e1a8e04be24d0780c89f7070568806d/unicode-math-table.tex)
with [UnicodeIt data](https://github.com/svenkreiss/unicodeit/blob/30cd22d1d5ef78a3233491b190a6b0a6fe783b74/unicodeit/data.py)
and Lean's script characters. It extracts command names, Unicode values, and
accent classes, adds aliases, groups mathematical alphabets, and derives
fractions and negations from Unicode data. The pinned links give access to the
complete upstream projects.

Named operators such as `\sin` and `\log` use plain text, following the
[standard LaTeX operator names](https://github.com/latex3/latex2e/blob/main/base/ltmath.dtx).

The unicode-math data is copyright Will Robertson, Philipp Stephani,
Joseph Wright, and Khaled Hosny under the [LPPL](LICENSE.LPPL). UnicodeIt is
copyright Sven Kreiss, Kyle Cranmer, and contributors under the
[MIT license](LICENSE-unicodeit), with portions from Günter Milde under the LPPL.
