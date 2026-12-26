let s:suite = themis#suite('yank')
let s:assert = themis#helper('assert')

const s:base_url = 'https://github.com/owner/repo/blob/main/a.txt'

function s:wait_for(condition) abort
  for _ in range(100)
    if eval(a:condition)
      return
    endif
    sleep 10m
  endfor
  throw 'Timed out: ' .. a:condition
endfunction

function s:suite.before_each() abort
  let g:yank_remote_url#use_direct_hash = v:false
  let s:temp = tempname()->resolve()
  call TestCreateRepository(s:temp, 'git@github.com:owner/repo.git')
  call writefile(['1', '2', '3', '4', '5'], s:temp .. '/a.txt')
  execute 'edit' fnameescape(s:temp .. '/a.txt')
  call cursor(1, 1)
  call setreg('"', '')
  call setreg('a', '')
endfunction

function s:suite.after_each() abort
  %bwipeout!
  unlet! g:yank_remote_url#use_direct_hash
  call delete(s:temp, 'rf')
endfunction

function s:suite.function_writes_to_the_default_register() abort
  call yank_remote_url#yank_url(2, 4)
  call s:assert.equals(getreg('"'), s:base_url .. '#L2+L4')
endfunction

function s:suite.function_writes_to_the_specified_register() abort
  execute "normal! \"a\<Cmd>call yank_remote_url#yank_url(1)\<CR>"
  call s:assert.equals(getreg('a'), s:base_url .. '#L1')
endfunction

function s:suite.command_yanks_the_current_line() abort
  call cursor(3, 1)
  YankRemoteURL
  call s:wait_for('!(getreg("\"")->empty())')
  call s:assert.equals(getreg('"'), s:base_url .. '#L3')
endfunction

function s:suite.command_yanks_the_range() abort
  2,4YankRemoteURL
  call s:wait_for('!(getreg("\"")->empty())')
  call s:assert.equals(getreg('"'), s:base_url .. '#L2+L4')
endfunction
