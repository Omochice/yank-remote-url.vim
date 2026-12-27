let s:suite = themis#suite('generate_url')
let s:assert = themis#helper('assert')

function s:open(path) abort
  execute 'edit' fnameescape(a:path)
  call cursor(1, 1)
endfunction

function s:catch_generate_url() abort
  try
    call yank_remote_url#generate_url(1)
  catch
    return v:exception
  endtry
  return ''
endfunction

function s:suite.before_each() abort
  let g:yank_remote_url#use_direct_hash = v:false
  let s:temp = tempname()->resolve()
  let s:repository = s:temp .. '/repository'
  call TestCreateRepository(s:repository, 'git@github.com:owner/repo.git')
  call writefile(['1', '2', '3', '4', '5'], s:repository .. '/a.txt')
endfunction

function s:suite.after_each() abort
  %bwipeout!
  unlet! g:yank_remote_url#use_direct_hash
  unlet! g:yank_remote_url#remote_name
  unlet! g:yank_remote_url#remote_separator_dict
  call delete(s:temp, 'rf')
endfunction

function s:suite.uses_the_commit_hash_by_default() abort
  unlet g:yank_remote_url#use_direct_hash
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/' .. TestGit(s:repository, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.points_to_a_single_line() abort
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/main/a.txt#L1')
endfunction

function s:suite.points_to_a_range() abort
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(2, 4),
        \ 'https://github.com/owner/repo/blob/main/a.txt#L2+L4')
endfunction

function s:suite.points_to_the_lines_selected_upward() abort
  call s:open(s:repository .. '/a.txt')
  execute "normal! 4GVkk\<Cmd>let s:url = yank_remote_url#generate_url(line('.'))\<CR>\<Esc>"
  call s:assert.equals(s:url, 'https://github.com/owner/repo/blob/main/a.txt#L2+L4')
endfunction

function s:suite.points_to_the_lines_selected_downward() abort
  call s:open(s:repository .. '/a.txt')
  execute "normal! 2GVjj\<Cmd>let s:url = yank_remote_url#generate_url(line('.'))\<CR>\<Esc>"
  call s:assert.equals(s:url, 'https://github.com/owner/repo/blob/main/a.txt#L2+L4')
endfunction

function s:suite.ignores_the_cursor_without_a_selection() abort
  call s:open(s:repository .. '/a.txt')
  call cursor(4, 1)
  call s:assert.equals(yank_remote_url#generate_url(2),
        \ 'https://github.com/owner/repo/blob/main/a.txt#L2')
endfunction

function s:suite.keeps_the_directory_of_a_nested_file() abort
  call mkdir(s:repository .. '/dir/nested', 'p')
  call writefile(['a'], s:repository .. '/dir/nested/b.txt')
  call s:open(s:repository .. '/dir/nested/b.txt')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/main/dir/nested/b.txt#L1')
endfunction

function s:suite.escapes_the_file_name() abort
  const l:cases = {
        \ 'a b.txt': 'a%20b.txt',
        \ 'c#.txt': 'c%23.txt',
        \ '100%.txt': '100%25.txt',
        \ 'what?.txt': 'what%3F.txt',
        \ 'あ.txt': '%E3%81%82.txt',
        \ }
  for [l:name, l:escaped] in items(l:cases)
    call writefile(['a'], s:repository .. '/' .. l:name)
    call s:open(s:repository .. '/' .. l:name)
    call s:assert.equals(yank_remote_url#generate_url(1),
          \ 'https://github.com/owner/repo/blob/main/' .. l:escaped .. '#L1', l:name)
    %bwipeout!
  endfor
endfunction

function s:suite.escapes_the_branch_name() abort
  call TestGit(s:repository, "switch --quiet --create 'fix/#1'")
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/fix/%231/a.txt#L1')
endfunction

function s:suite.keeps_a_slash_in_the_branch_name() abort
  call TestGit(s:repository, 'switch --quiet --create feat/x')
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/feat/x/a.txt#L1')
endfunction

function s:suite.follows_the_branch_after_switching() abort
  call s:open(s:repository .. '/a.txt')
  call yank_remote_url#generate_url(1)
  call TestGit(s:repository, 'switch --quiet --create next')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/next/a.txt#L1')
endfunction

function s:suite.converts_the_remote_to_a_web_url() abort
  const l:cases = {
        \ 'https://github.com/owner/repo': 'https://github.com/owner/repo',
        \ 'https://github.com/owner/repo.git': 'https://github.com/owner/repo',
        \ 'https://user@github.com/owner/repo.git': 'https://github.com/owner/repo',
        \ 'https://user:123token@github.com/owner/repo.git': 'https://github.com/owner/repo',
        \ 'http://user@git.example.com/owner/repo.git': 'http://git.example.com/owner/repo',
        \ 'https://git.example.com/@owner/repo.git': 'https://git.example.com/@owner/repo',
        \ 'git@github.com:owner/repo.git': 'https://github.com/owner/repo',
        \ 'git@gitlab.com:group/subgroup/repo.git': 'https://gitlab.com/group/subgroup/repo',
        \ 'gitea@git.example.com:owner/repo.git': 'https://git.example.com/owner/repo',
        \ 'ssh://git@github.com/owner/repo.git': 'https://github.com/owner/repo',
        \ 'ssh://git@gitlab.example.com:2222/owner/repo.git': 'https://gitlab.example.com/owner/repo',
        \ 'https://gitlab.com/group/subgroup/repo.git': 'https://gitlab.com/group/subgroup/repo',
        \ 'https://git.example.com:8443/owner/repo.git': 'https://git.example.com:8443/owner/repo',
        \ 'http://git.example.com:3000/owner/repo.git': 'http://git.example.com:3000/owner/repo',
        \ }
  for [l:remote, l:web] in items(l:cases)
    call TestGit(s:repository, 'remote set-url origin ' .. l:remote)
    call s:open(s:repository .. '/a.txt')
    call s:assert.equals(yank_remote_url#generate_url(1), l:web .. '/blob/main/a.txt#L1', l:remote)
    %bwipeout!
  endfor
endfunction

function s:suite.separates_a_range_according_to_the_host() abort
  const l:cases = {
        \ 'https://github.com/owner/repo': '#L1+L3',
        \ 'https://gitlab.example.com/owner/repo': '#L1-L3',
        \ 'https://gitbucket.example.com/owner/repo': '#L1+L3',
        \ 'https://unknown.example.com/owner/repo': '#L1+L3',
        \ }
  for [l:remote, l:fragment] in items(l:cases)
    call TestGit(s:repository, 'remote set-url origin ' .. l:remote)
    call s:open(s:repository .. '/a.txt')
    call s:assert.equals(yank_remote_url#generate_url(1, 3),
          \ l:remote .. '/blob/main/a.txt' .. l:fragment, l:remote)
    %bwipeout!
  endfor
endfunction

function s:suite.uses_the_configured_separator() abort
  let g:yank_remote_url#remote_separator_dict = { 'github.com': ':' }
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(1, 3),
        \ 'https://github.com/owner/repo/blob/main/a.txt#L1:L3')
endfunction

function s:suite.uses_the_configured_remote() abort
  call TestGit(s:repository, 'remote add upstream git@github.com:upstream/repo.git')
  let g:yank_remote_url#remote_name = 'upstream'
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/upstream/repo/blob/main/a.txt#L1')
endfunction

function s:suite.throws_outside_of_a_repository() abort
  call mkdir(s:temp .. '/plain')
  call s:open(s:temp .. '/plain/a.txt')
  call s:assert.match(s:catch_generate_url(), 'is non git repository$')
endfunction

function s:suite.throws_when_the_remote_is_missing() abort
  call TestGit(s:repository, 'remote remove origin')
  call s:open(s:repository .. '/a.txt')
  call s:assert.equals(s:catch_generate_url(), 'Remote URL is not found in origin')
endfunction

function s:suite.throws_when_the_branch_has_no_commit() abort
  call TestGit(s:repository, 'symbolic-ref HEAD refs/heads/empty')
  call s:open(s:repository .. '/a.txt')
  call s:assert.match(s:catch_generate_url(), 'packed-refs is not filereadable')
endfunction
