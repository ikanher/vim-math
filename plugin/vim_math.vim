scriptencoding utf-8

if exists('g:loaded_vim_math')
  finish
endif

let s:root = expand('<sfile>:p:h:h')
let s:symbols = json_decode(join(readfile(s:root . '/abbreviations.json'), "\n"))
let s:symbols['!='] = '≠'
let s:symbols['varepsilon'] = 'ε'
execute 'source ' . fnameescape(s:root . '/autoload/vim_math/latex.vim')
let g:loaded_vim_math = 1

let s:tab_mapping = maparg('<Tab>', 'i', 0, 1)
let s:snippet_tab = has('nvim')
      \ && get(s:tab_mapping, 'desc', '') ==# 'vim.snippet.jump if active, otherwise <Tab>'
let s:display_math = '\m\%([\\$]\)\@<!\$\$\(\%([^$\\]\|\\.\)\+\)\$\$$'

function! s:DelimitedMath(before, pattern) abort
  let math = matchlist(a:before, a:pattern)
  if empty(math)
    return [-1, '']
  endif
  return [strlen(a:before) - strlen(math[0]), vim_math#latex#expand(math[1], 0)]
endfunction

function! s:Replacement(before) abort
  for pattern in [
        \ s:display_math,
        \ '\m\%([\\$]\)\@<!\$\(\%([^$\\]\|\\.\)\+\)\$$',
        \ '\m\\\@<!\\(\(.\{-}\)\\)$',
        \ ]
    let [start, symbol] = s:DelimitedMath(a:before, pattern)
    if start >= 0
      return [start, symbol, -1]
    endif
  endfor

  let start = match(a:before, '\m\\')
  while start >= 0
    if start == 0 || a:before[start - 1] !=# '\'
      let source = strpart(a:before, start)
      let lean = get(s:symbols, strpart(source, 1), '')
      let latex = vim_math#latex#expand(source, 1)
      if !empty(latex) && (empty(lean) || get(g:, 'vim_math_latex_first', 1))
        return [start, latex, -1]
      elseif !empty(lean)
        return [start, substitute(lean, '\V$CURSOR', '', ''), stridx(lean, '$CURSOR')]
      endif
    endif
    let start = match(a:before, '\m\\', start + 1)
  endwhile
  return [-1, '', -1]
endfunction

function! s:ReplaceBeforeCursor(line, offset, start, symbol, cursor) abort
  if empty(a:symbol)
    return 0
  endif
  let replacement = strpart(a:line, 0, a:start) . a:symbol . strpart(a:line, a:offset)
  if setline('.', replacement) != 0
    return 0
  endif
  " Vim and Neovim both use byte columns for cursor placement.
  call cursor(line('.'), a:start + (a:cursor < 0 ? strlen(a:symbol) : a:cursor) + 1)
  return 1
endfunction

function! s:CloseDisplayMath() abort
  if !pumvisible() && col('.') > 1
    let line = getline('.')
    let offset = col('.') - 1
    if line[offset - 1] ==# '$'
      let [start, symbol] = s:DelimitedMath(strpart(line, 0, offset) . '$', s:display_math)
      if s:ReplaceBeforeCursor(line, offset, start, symbol, -1)
        return
      endif
    endif
  endif
  call feedkeys('$', 'int')
endfunction

function! s:Expand(use_tab) abort
  if a:use_tab && s:snippet_tab && luaeval('vim.snippet.active({ direction = 1 })')
    lua vim.snippet.jump(1)
    return
  endif

  if !pumvisible()
    let line = getline('.')
    let offset = col('.') - 1
    let [start, symbol, cursor] = s:Replacement(strpart(line, 0, offset))
    if s:ReplaceBeforeCursor(line, offset, start, symbol, cursor)
      return
    endif
  endif

  if a:use_tab
    call feedkeys("\<Tab>", 'in')
  endif
endfunction

inoremap <silent> <Plug>(VimMathExpand) <Cmd>call <SID>Expand(0)<CR>
if get(g:, 'vim_math_map_tab', 1) && (empty(s:tab_mapping) || s:snippet_tab)
  inoremap <silent> <Tab> <Cmd>call <SID>Expand(1)<CR>
endif
if get(g:, 'vim_math_auto_display', 1) && empty(maparg('$', 'i'))
  inoremap <silent> $ <Cmd>call <SID>CloseDisplayMath()<CR>
endif
