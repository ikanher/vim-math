scriptencoding utf-8

let s:table_path = expand('<sfile>:p:h:h:h') . '/latex.json'
let s:data = json_decode(join(readfile(s:table_path), "\n"))
let s:fonts = {'mathbold': 'bfit', 'boldsymbol': 'bfit', 'bm': 'bfit', 'mathds': 'bb'}

function! s:Take(state, pattern) abort
  let token = matchstr(a:state.rest, a:pattern)
  let a:state.rest = strpart(a:state.rest, strlen(token))
  return token
endfunction

function! s:Argument(state) abort
  call s:Take(a:state, '\m^\s*')
  return s:Atom(a:state)
endfunction

function! s:Script(marker, argument) abort
  let result = ''
  for character in split(a:argument, '\m\zs')
    if character =~# '\m^\s$'
      continue
    endif
    let glyph = get(s:data.scripts, a:marker . character, '')
    if empty(glyph)
      throw 'vim-math: unsupported'
    endif
    let result .= glyph
  endfor
  return result
endfunction

function! s:WithScripts(state, atom) abort
  let scripts = {}
  while a:state.rest =~# '\m^\s*[_^]'
    let marker = trim(s:Take(a:state, '\m^\s*[_^]'))
    if has_key(scripts, marker)
      throw 'vim-math: unsupported'
    endif
    let scripts[marker] = s:Script(marker, s:Argument(a:state))
  endwhile
  return a:atom . get(scripts, '_', '') . get(scripts, '^', '')
endfunction

function! s:Sequence(state) abort
  let result = ''
  while !empty(a:state.rest) && a:state.rest[0] !=# '}'
    let result .= s:WithScripts(a:state, s:Atom(a:state))
  endwhile
  return result
endfunction

function! s:Parenthesize(text) abort
  return strchars(a:text, 1) == 1 || a:text =~# '\m^\d\+$' ? a:text : '(' . a:text . ')'
endfunction

function! s:Command(state, token) abort
  let name = strpart(a:token, 1)
  let style = get(s:fonts, name, substitute(name, '\m^\%(math\|sym\)', '', ''))
  if style !=# name && has_key(s:data.alphabets, style)
    let result = ''
    for character in split(s:Argument(a:state), '\m\zs')
      let result .= get(s:data.alphabets[style], character, character)
    endfor
    return result
  elseif index(['text', 'textrm', 'mathrm', 'symup', 'operatorname', 'ensuremath'], name) >= 0
    return s:Argument(a:state)
  elseif name ==# 'textsuperscript' || name ==# 'textsubscript'
    return s:Script(name ==# 'textsuperscript' ? '^' : '_', s:Argument(a:state))
  elseif index(['left', 'middle', 'right'], name) >= 0
    let delimiter = s:Argument(a:state)
    return delimiter ==# '.' ? '' : delimiter
  elseif index(['frac', 'dfrac', 'tfrac', 'sfrac', 'cfrac'], name) >= 0
    let top = trim(s:Argument(a:state))
    let bottom = trim(s:Argument(a:state))
    return get(s:data.fractions, top . '/' . bottom,
          \ s:Parenthesize(top) . '⁄' . s:Parenthesize(bottom))
  elseif name ==# 'sqrt' && !empty(a:state.rest)
    let index = s:Take(a:state, '\m^\s*\[[^][]\+\]')
    if empty(index) && a:state.rest =~# '\m^\s*\['
      throw 'vim-math: unsupported'
    endif
    let root = empty(index) ? '' : trim(trim(index), '[]')
    let radical = root ==# '3' ? '∛' : root ==# '4' ? '∜' : '√'
    if !empty(root) && index(['2', '3', '4'], root) < 0
      let radical = s:Script('^', root) . radical
    endif
    return radical . s:Parenthesize(s:Argument(a:state))
  elseif name ==# 'not' || has_key(s:data.accents, a:token)
    let argument = s:Argument(a:state)
    if strchars(argument, 1) != 1
      throw 'vim-math: unsupported'
    endif
    if name ==# 'not'
      return get(s:data.negations, argument, argument . '̸')
    endif
    return argument . s:data.accents[a:token]
  elseif has_key(s:data.replacements, a:token)
    return s:data.replacements[a:token]
  endif
  throw 'vim-math: unsupported'
endfunction

function! s:Atom(state) abort
  let token = s:Take(a:state, '\m^\%(\\[A-Za-z]\+\|\\.\|.\)')
  if token ==# '{'
    let content = s:Sequence(a:state)
    if empty(s:Take(a:state, '\m^}'))
      throw 'vim-math: unsupported'
    endif
    return content
  elseif token ==# '' || token =~# '\m^[}^_$%&#]$'
    throw 'vim-math: unsupported'
  elseif token[0] ==# '\'
    return s:Command(a:state, token)
  endif
  return token
endfunction

function! vim_math#latex#expand(source, single) abort
  if has_key(s:data.replacements, a:source)
    return s:data.replacements[a:source]
  endif
  let state = {'rest': a:source}
  try
    let result = a:single ? s:WithScripts(state, s:Atom(state)) : s:Sequence(state)
    return empty(state.rest) ? result : ''
  catch /^vim-math: unsupported$/
    return ''
  catch /:E132:/
    return ''
  endtry
endfunction
