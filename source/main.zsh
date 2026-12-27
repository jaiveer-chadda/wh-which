#!/usr/bin/env zsh

# ——————————————————————————————————————————————————————————————————————————— #

zmodload zsh/parameter

# -w For each name, print `name: word` where word is one of
#    alias, builtin, command, function, hashed, reserved or
#    none, according as name corresponds to an alias, a
#    built-in command, an external command, a shell function,
#    a ```command defined with the hash builtin```, a reserved word,
#    or is not recognised.

# ——————————————————————————————————————————————————————————————————————————— #
# ── ─── Main Entry Point ─── ───────────────────────────────────────────────── #

function wh () {

  # —— init & set shell options ———————————————————————————————————————— #

  setopt local_options warn_create_global typeset_silent
  setopt extended_glob

  local MATCH
  local -i 10 MBEGIN MEND
  local -a match mbegin mend

  local -r ROOT_FUNCNAME="${(%):-%N}"

  # —— user options ———————————————————————————————————————————————————— #

  local u_tabsize= u_colour='auto' colour_arg='always'
  local -i 10 TABSIZE=4

  local -i 2 find_all=1 mark_alias_r=1 do_posix_for_if=1 cmd_only=0 btin_only=0
  local -i 2 do_colour=1 do_double_dash=1 resolve_cmd_case=1 do_decorations=1

  # find_all         `-a | --all`
  # ‾‾‾‾‾‾‾‾
  #   return after finding the first match - i.e. the interpretation of the
  #     command that'll be used if you were to type it into the prompt
  #
  # cmd_only         `-c | --cmd-only`
  # ‾‾‾‾‾‾‾‾
  #   only look through `$PATH` - don't check anything else
  #
  # btin_only        `-b | --btin-only`
  # ‾‾‾‾‾‾‾‾‾
  #   only consider builtin functions - don't check anything else
  #
  # (cmd|btin)_only  `-A | --all-types`
  # ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
  #   disable the `--cmd-only` and `--btin-only` options
  #
  # do_colour        `   | --colour`
  # ‾‾‾‾‾‾‾‾‾
  #   override the default colour settings
  #
  # TABSIZE          `-t | --tabs`
  # ‾‾‾‾‾‾‾
  #   how many spaces tabs found in function bodies should be expanded to
  #
  # mark_alias_r     `-r | --alias-r`
  # ‾‾‾‾‾‾‾‾‾‾‾‾
  #   should non-global/suffix aliases be marked as `alias -r name=...`?
  #
  # do_double_dash   `-d | --double-dash`
  # ‾‾‾‾‾‾‾‾‾‾‾‾‾‾
  #   should `--` be used before function/alias names that start with a dash?
  #
  # do_decorations   `-x | --do-decorations`
  # ‾‾‾‾‾‾‾‾‾‾‾‾‾‾
  #   should dividing lines be drawn between entries / types ?
  #
  # do_posix_for_if  `-p | --posix-loops`
  # ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
  #   should if statements be ` if then else fi` or ` if { } else { }`?
  #
  # resolve_cmd_case `-C | --resolve-case`
  # ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
  #   should (e.g.) `eChO` be resolved to `echo`, as the shell does?

  if [[ ! -t 1 || -z NO_COLOR ]] do_colour=0 colour_arg='never'

  # ———————————————————————————————————————————————— #

  local opt optarg
  local -a opts

  while (( $# )) {

    # ———————————————————————————————————————————————— #

    # `optarg` will be the next argument by default
    optarg="$2"

    case "$1" {
      # long options should be treated as normal
      ( --* ) opts=( "$1" ) ;;

      ( [-+]* ) {
        opts=( "${1[1]}${(@s::)^1[2,-1]}" )
        if [[ $1 == *=* ]] optarg="${1#*=}"
      } ;;

      ( * ) break 1 ;;
    }

    # ———————————————————————————————————————————————— #

    for opt in "${(@)opts}"; {
      case "$opt" {
        ( -a | --all             )         find_all=1 ;; # default `true`
        ( +a | --no-all          )         find_all=0 ;;

        ( -c | --cmd-only        )         cmd_only=1 ;; # default `false`
        ( -b | --btin-only       )        btin_only=1 ;; # default `false`

        ( -r | --alias-r         )     mark_alias_r=1 ;; # default `true`
        ( +r | --no-alias-r      )     mark_alias_r=0 ;;

        ( -d | --double-dash     )   do_double_dash=1 ;; # default `true`
        ( +d | --no-double-dash  )   do_double_dash=0 ;;

        ( -x | --decorations     )   do_decorations=1 ;; # default `true`
        ( +x | --no-decorations  )   do_decorations=0 ;;

        ( -p | --posix-loops     )  do_posix_for_if=1 ;; # default `true`
        ( +p | --short-loops     )  do_posix_for_if=0 ;;

        ( -C | --resolve-case    ) resolve_cmd_case=1 ;; # default `true`
        ( +C | --no-resolve-case ) resolve_cmd_case=0 ;;

        ( -A | --all-types   ) cmd_only=0 btin_only=0 ;; # default `false * 2`

        # ———————————————————————————————————————————————— #

        ( --colo(u|)r(=*|) ) {
          if [[ $opt == *=* ]] {
            u_colour=${opt#*=}

            case "$u_colour" {
              ( auto   ) ;;
              ( always ) do_colour=1 colour_arg=always ;;
              ( never  ) do_colour=0 colour_arg=never  ;;
              ( *      ) {
                wh::error colour
                return 1
              } ;;
            }

          } else {
            #r)FIXME
            if [[ $optarg == (always|auto|never) ]] {
              u_colour=$optarg
              shift

            } else {
              u_colour=always
            }
          }
        } ;;

        # ———————————————————————————————————————————————— #

        ( -t(=*|) | --tabs(ize|)(=*|) ) {
          if [[ $opt == *=* ]] { u_tabsize=${opt#*=}      } \
          else                 { u_tabsize=$optarg; shift }

          if [[ $u_tabsize != <1-> ]] {
            wh::error tabsize
            return 1
          }

          TABSIZE=$u_tabsize
        } ;;

        # ———————————————————————————————————————————————— #

        (   --   ) shift; break 2 ;;
        ( [+-]?* ) wh::error option; return 1 ;;
        (   *    ) break 2 ;;
      }
    }

    # ———————————————————————————————————————————————— #

    shift
  }

  if (( cmd_only && btin_only )) wh::error cmd-btin

  # —— base colour definitions ————————————————————— #

  local RESET BLD NOBLD DIM NODIM UDL NOUDL \
    GRY LGY DGY LRD RED ORA YEL GRN LGR LCY CYN BLU LBL PUR MAG LMA

  if (( do_colour )) {
    RESET=$'\e[m'

    BLD=$'\e[1m' NOBLD=$'\e[22m'
    DIM=$'\e[2m' NODIM=$'\e[22m'
    UDL=$'\e[4m' NOUDL=$'\e[24m'

    # note: `$LGY` (103) is a blueish-purple grey, and `$GRY` is slightly blue
    GRY=$'\e[2;97m' LGY=$'\e[38;5;103m' DGY=$'\e[38;5;238m'

    RED=$'\e[31m' LRD=$'\e[91m'
    ORA=$'\e[38;5;216m'
    YEL=$'\e[93m'
    GRN=$'\e[32m' LGR=$'\e[92m'
    CYN=$'\e[36m' LCY=$'\e[96m'
    BLU=$'\e[34m' LBL=$'\e[94m'
    PUR=$'\e[38;5;170m'
    MAG=$'\e[35m' LMA=$'\e[95m'
  }

  # —— colour & graphical definitions —————————————— #

  local -r RESWORD_CLR="$LMA" OPTIONS_CLR="$PUR"
  local -r BUILTIN_CLR="$LRD" COMMAND_CLR="$LBL"
  local -r COMMENT_CLR="$LGY" COMHASH_CLR="$DGY" HEADERS_CLR="$LRD$BLD"
  local -r DIVIDER_CLR="$LGY" SEMIDIV_CLR="$DGY" PRECMDS_CLR="$GRN$UDL"

  local -r COMMENT="$COMHASH_CLR#$COMMENT_CLR"
  local -r BKTIC="$DIM\`$NODIM" COMMA="$DIM,$NODIM"

  local -r DISABLED_MSG="$RED${DIM}[$NODIM disabled $DIM]$RESET"
  local -r DISB_COMMENT="$COMHASH_CLR# $DISABLED_MSG"

  local -r   LOADED_MSG="$LGR$DIM(${NODIM}""loaded$DIM)$RESET"
  local -r UNLOADED_MSG="$YEL$DIM(${NODIM}unloaded$DIM)$RESET"

  local -r  SYMLINK_ARROW=" $GRY-->$RESET "
  local -r REALPATH_ARROW=" $MAG==>$RESET "

  local -ri 10 TITLE_PAD=3  # `$DIVI_CHR` could also be `═`
  local -r DIVI_CHR='─' SEMI_CHR='─' INDENT_CHR='│'
  local -r INDENTATION="${(r:TABSIZE - 1:)}$DGY$INDENT_CHR$RESET"

  local -r NL=$'\n' HT=$'\t' SP=\  SQ=\' DQ=\" EQ=\=

  # —— parsing & pattern definitions ——————————————— #

  local -ra SEARCH_ORDER=(
    {,dis_}{,g,s}aliases  # regular, global, and suffix aliases

    {,dis_}reswords       # these are both arrays - all others are assocs
    {,dis_}functions      # sources: functions_source, dis_functions_source
    {,dis_}builtins

    commands              # commands can't be disabled
  )

  local -r PRECMD='-|builtin|command|exec|nocorrect|noglob'

  local -ra COMMAND_TYPES=(
    'Bourne-Again shell script *'     "$RED"  '' 'bash script'
    'POSIX shell script *'            "$BLU"  '󱆃' 'bourne shell script'
    "Paul Falstad's zsh script *"     "$ORA"  '' 'zsh script'
    'Python script *'                 "$YEL"  '󰌠' 'python script'
    'Perl script *'                   "$LCY"  '' 'perl script'

    'a (*) script text executable *'  "$MAG"  '' '$match[1] script'

    'Mach-O 64-bit executable *'      "$LRD"  '' 'mach-o binary'
    'Mach-O universal binary with *'  "$PUR"  '' 'multi-arch binary'
    '*'                               "$LGR"  '' 'binary executable'
  )

  # —— external command definitions ———————————————— #

  local -ra COLOUR_PAGER_CMD=(
    bat --style=plain --paging=never --language=zsh --color="$colour_arg"
  )

  local -ra FILE_CMD=(
    file -E --dereference --brief --preserve-date
      --exclude=compress --exclude=tar --exclude=json --exclude=cdf
  )

  local -ra RECURSE_CMD=(
    "$ROOT_FUNCNAME" --no-all --no-decorations --colour=$colour_arg
  )

  # allow the entire private use area
  #  will set `$LESSUTFCHARDEF`
  local -r LESS_UTF='E000-F8FF:p,F0000-FFFFD:p,100000-10FFFD:p'
  local -a PAGER_CMD=( "${(@z)PAGER}" )

  # if `$PAGER` is unset, or is just `less ...`, then set `less`'s settings
  if [[ $PAGER == (less(\ *|)|) ]] {
    PAGER_CMD=( =less --quit-if-one-screen "${(@z)LESS}" )
  }

  # —— ————————————————————————————————————————————————————————————————— #
  # —— parse & process inputs —————————————————————————————————————————— #

  local -ra inputs=( "$@" )
  if ! (( $#inputs )) wh::error no-input && return 1

  local -i 10 divider_len semidiv_len

  (( $#inputs > 1
    ? ( divider_len = COLUMNS / 2, semidiv_len = COLUMNS / 2 )
    : ( divider_len = COLUMNS / 2, semidiv_len = COLUMNS / 4 )
  ))

  local input=
  local -a output_lines=( )
  local -i 10 input_idx=0
  for input in "${(@)inputs}"; wh::process_input

  # —— clean up output ————————————————————————————————————————————————— #

  local output="${(F)output_lines}"

  if [[ -z $output ]] return 1

  if (( do_decorations )) {
    output+="$NL$DIVIDER_CLR${(pr:divider_len::$DIVI_CHR:)}$RESET"
  } else {
    # if there are no decorations, then there'll be an
    output="${output%$NL}"
  }

  # —— output & return ————————————————————————————————————————————————— #

  local -i 10 retcode=0

  # if the output's going to overflow the screen, use a pager to display it
  if (( ! do_decorations && $#output_lines >= LINES + 8 )) {
    # pipe the output to an anonymous function,
    #  then dispatch to the specific pager from within that anonymous function
    <<< "$output" () {
      # if the selected pager is `less`, then set `$LESSUTFCHARDEF`
      if [[ $PAGER_CMD[1] != less ]]  { "${(@z)PAGER_CMD}" } \
      else { LESSUTFCHARDEF="$LESS_UTF" "${(@z)PAGER_CMD}" }
      # if there was an issue with the pager, note it down
      retcode=$?
    }

  # if the output is shorter than the screen height, just print it directly
  } else {
    echo -E - "$output"
  }

  if (( retcode )) wh::error pager-err
  return retcode

  # ———————————————————————————————————————————————————————————————————— #
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── process_input () ── ───────────────────────────────────────────────── #

function wh::process_input () { # <- wh

  (( input_idx++ ))

  # —— find applicable types ——————————————————————— #

  local -a types=()
  wh::process_input::find_types

  if ! (( $#types )) wh::error not-found && return  # move on to next input

  # —— add header / divider ———————————————————————— #

  # add an initial header / dividing line
  if (( do_decorations )) {
    if (( $#inputs == 1 )) {
      output_lines+="$DIVIDER_CLR${(pr:divider_len::$DIVI_CHR:)}$RESET"

    } else {
      local -ri 10 title_adj=divider_len-TITLE_PAD-2

      local title="$input"  # if `$input` is too long, abbreviate its name
      if (( $#input >= title_adj )) title="${(r: title_adj - 4 ) :)input} ..."

      local header=  # add a newline before all but the first input
      if (( input_idx != 1 )) header+=$NL

      header+="$DIVIDER_CLR${(pr: TITLE_PAD ::$DIVI_CHR:)}$HEADERS_CLR $title "
      header+="$NOBLD$DIVIDER_CLR${(pr: title_adj - $#title ::$DIVI_CHR:)}"

      output_lines+="$header$RESET"
    }
  }

  # —— determine type categories ——————————————————— #

  local -i 10 type_idx=0
  local -i 2 is_disabled=0
  local type type_func disabled_msg

  for type in "${(@)types}"; {
    (( type_idx++, is_disabled = 0 ))
    disabled_msg= type_func="$type"

    if [[ $type == dis_* ]] {
      is_disabled=1 disabled_msg="$DISABLED_MSG"  # mark the input as disabled
      # remove the `dis_` from the start of `$type`
      type_func="${type_func#dis_}"
    }

    # all alias types will share the same function
    if [[ $type_func == [gs]aliases ]] type_func="${type_func#?}"

    # prepend the namespace prefix to the type_func
    type_func="wh::$type_func"

    # if `wh::$type_func` isn't a function, then something's gone wrong
    #  this should basically never run, but it's here as a backup
    if ! [[ $functions[(Ie)$type_func] ]] wh::error type-err && continue

    # —— send input for processing —————— #

    "$type_func"  # run the function associated with this type

    # add a dividing line after the visualisation function's been run
    if (( do_decorations && type_idx != $#types )) {
      output_lines+="$SEMIDIV_CLR${(pr:semidiv_len::$SEMI_CHR:)}$RESET"
    }
  }
}

# —— process_input::find_types () ——————————————————————————————————————————— #

function wh::process_input::find_types () { # <- wh::process_input <- wh
  # check if the input is each of the the associative/regular arrays
  #  - for assoc   arrays, we need to check that the match's strlen isn't 0
  #  - for regular arrays, we need to check that the match's index  isn't 0
  local type dir
  for type in "${(@)SEARCH_ORDER}"; {
    ## FIXME: this is really hacky - I don't rly like it using `continue`
    if [[ $btin_only -ne 0 && $type != *builtins ]] continue

    if [[ $type == 'commands' ]] {
      # the names `/`, `.`, and `..` can never be valid command names, and will
      #  be incorrectly interpreted as filepaths, so they should be skipped
      if [[ $input == ([/.]|..) ]] continue

      # for commands, we can't just check the assoc, because it doesn't work
      #  case-insensitively - e.g. if `$input = LS`, we need to match `/bin/ls`
      # therefore, we have to manually go through every path in `$path`,
      #  and check whether a path to the executable exists
      for dir in "${(@)path}"; { # stop searching after the first match
        if [[ -e $dir/$input ]] { types+="$type"; break 1 }
      }

    } elif ! (( cmd_only )) {
      if [[ ${(Pt)type} == *association* ]] {
        if [[ ${${(P)type}[(Ie)$input]} ]] types+="$type"
      } else {
        if (( ${${(P)type}[(Ie)$input]} )) types+="$type"
      }
    }

    # if we found something, and we're only getting 1 match, then stop here
    if (( $#types && ! find_all )) return
  }
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── aliases () ── ─────────────────────────────────────────────────────── #

function wh::aliases () { # <- wh::process_input <- wh

  # —— format input ———————————————————————————————— #

  local -r alias_type="${${type#dis_}[1]}"
  local -r alias_body="${${(P)type}[$input]}"

  # —— determine quoting rules ————————————————————— #

  # TODO: improve - it isn't great, but it'll do for now
  local quote=
  case "$alias_body" {
    ( *"$SQ"* ) quote='"' ;;
    ( *"$DQ"* ) quote="'" ;;
    ( *"$EQ"* ) ;&
    ( *"$SP"* ) quote="'" ;;
    ( *       ) quote=    ;;
  }

  quote="${quote:+$DIM$LGR$quote$RESET}"

  # —— find exact aliases —————————————————————————— #

  local simple_cmd= do_only=
  match=( )

  if [[ $alias_body ==
    [[:space:]]#(#b)(($~PRECMD)[$SP$HT]##|=|)([[:IDENT:]]##)[[:space:]]#
      && $match[3] != $input
  ]] {
    simple_cmd="$match[3]"
    if   [[ $match[2] == command || $match[1] == '=' ]] { do_only=cmd  } \
    elif [[ $match[2] == builtin                     ]] { do_only=btin }
  }

  # —— set --options ——————————————————————————————————————————————————— #

  local line="${RESWORD_CLR}alias "
  local opts_str=

  # if the alias is global or suffixed, then add the options unconditionally
  if [[ $alias_type == [gs] ]] { opts_str+="-$alias_type " } \
  elif (( mark_alias_r ))      { opts_str+="-r "           }
  # if it's a normal alias, then (based on the user's choice), add the `-r` opt

  # if the alias' name starts with a hyphen
  #  then it'd have to be defined as `alias -- -name`
  if [[ $do_double_dash -ne 0 && $input[1] == '-' ]] opts_str+='-- '

  # only add the options colour if the options string is actually defined
  line+="${opts_str:+$OPTIONS_CLR$opts_str}"

  # `name` and `=` in `alias -- name=def`
  line+="$COMMAND_CLR$input$LCY="

  # —— syntax highlighting ————————————————————————— #

  # pass the entire alias body straight to `bat` - it'll highlight everything
  line+="$quote$(
    "${(@z)COLOUR_PAGER_CMD}" <<< "$alias_body"
  )$quote"

  # —— non-simple command return ——————————————————————————————————————— #

  if [[ -z $simple_cmd ]] {
    # if the alias is disabled, add a warning after the alias' body
    output_lines+="$line $disabled_msg"
    return
  }

  # —— simple command recursion ———————————————————————————————————————— #

  local wh_output=; wh_output="$(
    "${(@z)RECURSE_CMD}" ${do_only:+--${do_only}-only} \
      -- $simple_cmd 2>/dev/null
  )" || wh_output=

  local cmd_clr="$COMMAND_CLR"
  if [[ -z $wh_output ]] cmd_clr="$LRD"

  output_lines+="$line$COMMA where $cmd_clr$BKTIC$simple_cmd$BKTIC$RESET is"

  if [[ -z $wh_output ]] {
    output_lines[-1]+=' unknown'
  } else {
    output_lines+=( "$INDENTATION ${(@f)^wh_output}" )
  }

  # ———————————————————————————————————————————————————————————————————— #
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── reswords () ── ────────────────────────────────────────────────────── #

function wh::reswords () { # <- wh::process_input <- wh
  output_lines+="$RESWORD_CLR$input$RESET : shell reserved word $disabled_msg"
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── functions () ── ───────────────────────────────────────────────────── #

function wh::functions () { # <- wh::process_input <- wh

  # —— format input ———————————————————————————————— #

  # get the function body from the assoc array (`functions` / `dis_functions`)
  #  and split it by line
  local -a func_lines=( "${(@f)${(P)type}[$input]}" )

  # —— parse function redirect ————————————————————— #

  local redirect=

  # if the function is entirely defined in a group with a redirect
  #  i.e. `function name () { ... } >&2`
  if [[ $func_lines[+1] == '{' && $func_lines[-1] == '}'* ]] {
    # then capture the redirect (so we can add it back later)
    redirect="${func_lines[-1]#\} }"
    # and remove the outer `{` group `}` (remove the first and last lines)
    shift    func_lines
    shift -p func_lines
  }

  # —— replace tabs w spaces ——————————————————————— #

  # match any (or 0) tabs at the beginning of each line
  #  however many tabs we captured, replace them with `$TABSIZE` spaces
  # at a minimum, if we don't capture anything (`$#MATCH == 0`), add `1` tab
  func_lines=(
    "${(@)func_lines/#(#m)$HT#/${(r.( $#MATCH ? $#MATCH : 1 ) * TABSIZE.)}}"
  )

  # —— prettify for / if statements ———————————————— #

  # re-join the lines into one big string
  local body="${(F)func_lines}"

  # if using POSIX-style if/for/while/etc statements...
  if (( do_posix_for_if )) {
    # simply replace `then`/`do` at the beginning of a line with `; then/do`
    body="${body//$NL$SP#(#b)(then|do)$NL/; $match[1]$NL}"

  } else {
    # if, however, we're using zsh's short loops, then:
    # replace `then` with `{` and `for` with `; {`
    body="${body//$NL$SP#then$NL/ {$NL}"
    body="${body//$NL$SP#do$NL/; {$NL}"

    # add brackets to all the `if` / `elif` / `else` statements
    body="${body//$NL(#b)($SP#)(fi|done)($NL|(#e))/$NL$match[1]\}$NL}"
    body="${body//$NL(#b)($SP#)elif/$NL$match[1]\} elif}"
    body="${body//$NL(#b)($SP#)else/$NL$match[1]\} else {}"

    # note: the reason short loops aren't the default is because
    #  `bat` isn't able to parse them correctly
  }

  # —— find function source ———————————————————————— #

  # add `_source` to the end of the array's name
  #  (i.e. `dis_functions` --> `dis_functions_source`)
  # then get the name of the current function from the assoc array
  local func_source="${${(P)${type/%/_source}}[$input]}"

  # if `func_source` is empty, it's likely an autoloaded function
  if [[ -z $func_source ]] {
    local _path # go fish !!

    # look through all function paths for a file matching this function's name
    for _path in "${(@)fpath}"; {
      if [[ -f "$_path/$input" ]] {
        func_source="$_path/$input"
        break  # stop searching at the first match
      }
    }

    # if we _still_ couldn't find anything, assume it's a repl-defined function
    if [[ -z $func_source ]] func_source='defined in the repl'
  }

  # —— set --options ——————————————————————————————————————————————————— #

  local line="${RESWORD_CLR}function "
  local opts_str=

  # get the function body using `typeset -f`
  #  ignore the body's first line (`[^$NL]##${NL}`)
  # if the second line contains `# traced`, then we know this function has `-T`
  # INFO: afaik, this is the only reliable way to tell if a function is traced
  if [[ "$( typeset -f -- "$input" )" ==
    [^$NL]##${NL}[[:space:]]#'# traced'$NL*
  ]] opts_str+='-T '

  # if the function's name starts with a hyphen
  #  then it'd have to be defined as `function -- -name () { ... }`
  if [[ $do_double_dash -ne 0 && $input[1] == '-' ]] opts_str+='-- '

  # only add the options colour if the options string is actually defined
  line+="${opts_str:+$OPTIONS_CLR$opts_str}"

  # —— colourise & assemble ———————————————————————— #

  # `function -T --` has been added so far
  #  now add `funcname () {`
  line+="$COMMAND_CLR$input$RED () {"
  # if the function is disabled, add a comment after the opening bracket
  if (( is_disabled )) line+="  $DISB_COMMENT"

  # pass the (majority of the) function body to `bat` for highlighting
  line+="$RESET$NL$( "${(@z)COLOUR_PAGER_CMD}" <<< "$body" )$NL"
  line+="$RED}$RESET" # add the closing `}`

  # if we captured a redirect earlier, add it to the end of the function body,
  #  using `bat` to highlight any tokens
  if [[ -n $redirect ]] line+=" $( "${(@z)COLOUR_PAGER_CMD}" <<< "$redirect" )"

  # —— output & return ————————————————————————————— #

  # add the function's source path as a comment before the body
  output_lines+="$COMMENT ${func_source/#$HOME/~}$RESET"
  # then output the "line" (which isn't actually a single line but ykwim)
  output_lines+=( "${(@f)line}" )

  # ———————————————————————————————————————————————— #
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── builtins () ── ────────────────────────────────────────────────────── #

function wh::builtins () { # <- wh::process_input <- wh
  local -r line="${PRECMDS_CLR}builtin$RESET $BUILTIN_CLR$input$RESET"

  # add an extra message to the end of the builtin's name to specify whether
  #  it's a loaded/unloaded builtin (zsh calls these `defined` / `undefined`)
  local load_msg="$LOADED_MSG"
  if [[ "${${(P)type}[$input]}" == 'undefined' ]] load_msg="$UNLOADED_MSG"

  # add the disabled message at the end (if applicable)
  output_lines+="$line  $COMMENT zsh builtin - $load_msg $disabled_msg"
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── commands () ── ────────────────────────────────────────────────────── #

function wh::commands () { # <- wh::process_input <- wh

  # —— parse $PATH for matches ————————————————————— #

  local dir cmd_path
  local -a match_arr magic_arr path_match

  # iterate through `$path` ( ≈ `$PATH`), trying to find each occurrence
  #  of the input name in those directories
  for dir in "${(@)path}"; {
    # if it doesn't exist, move on & keep searching
    if ! [[ -e "$dir/$input" ]] continue

    cmd_path="$dir/$input"

    # since macos uses unix's case-insensitive but case-preserving file naming
    #  conventions, an input of `cLEaR` would pass `test -e`, but wouldn't
    #  make much sense as an output, since `/usr/bin/cLEaR` doesn't exist,
    #   but `/usr/bin/clear` does
    if (( resolve_cmd_case )) {
      # this glob pattern resolves the path to its _actual_ casing
      path_match=( (#i)$~~cmd_path(DN) )
      # this is almost an assertion - it shouldn't be possible to get >1 match
      if ! (( $#path_match == 1 )) wh::error mult-cmd

      # replace the command path with its case-resolved version
      cmd_path="$path_match[1]"
    }

    # save the case-resolved (if applicable) command path
    match_arr+="$cmd_path"
    # while we have the path of the command, pass it through `file`
    #  to get some additional information about the executable
    magic_arr+="$( "${(@z)FILE_CMD}" -- "$cmd_path" )"

    # if we only want the first match, then don't bother going any further
    if ! (( find_all )) break
  }

  # —— iterate through matches ————————————————————————————————————————— #

  local -i 10 i
  local -a links
  local -i 2 is_exe
  local target magic_out line realpath fmt_path last_path

  # zip the command paths and their `file` outputs together,
  #  so we can iterate through them simultaneously
  for cmd_path magic_out in "${(@)match_arr:^magic_arr}"; {

    # —— resolve symlinks ———————————————————————————— #

    target="$cmd_path" realpath= line= links=()

    # while we haven't found the target file (`$target` is a symlink)
    while [[ -h $target ]] {
      # resolve the symlink, and add it to the `$links` array
      target="$( readlink -- "$target" )" || break
      links+="$target"
    }

    # —— add symlinks to output —————————————————————— #

    # send the initial path off for formatting
    #  if there aren't any links, then this path is the executable itself
    fmt_path="$cmd_path" is_exe=$(( $#links == 0 ))
    wh::commands::path

    if (( $#links )) {
      last_path="$links[-1]"

      # iterate through each link, format it, and add it to the line
      for i in {1..$#links}; {
        line+="$SYMLINK_ARROW"

        # the last "link" in the array is the actual executable
        fmt_path="$links[i]" is_exe=$(( i == $#links ))
        wh::commands::path
      }

    } else {
      last_path="$cmd_path"
    }

    # —— get realpath ———————————————————————————————— #

    realpath="$( realpath -q -- "$cmd_path" )"

    # if the final link isn't the same as the executable's `realpath`, then
    #  add an arrow to show its path with _all_ symlinks resolved
    if [[ -n "$realpath" && "$realpath" != "$last_path" ]] {
      line+="$NL$REALPATH_ARROW"

      # the `realpath` will always be an executable
      fmt_path="$realpath" is_exe=1
      wh::commands::path
    }

    # —— output —————————————————————————————————————— #

    # format / resolve the output of the `file` command that we got earlier
    wh::commands::magic

    # then add the formatted line (the path(s)) to the output
    output_lines+="$line"

    # if we're not on the last path, add a dividing line
    if [[ $do_decorations -ne 0 && $cmd_path != $match_arr[-1] ]] {
      output_lines+="$SEMIDIV_CLR${(pr:semidiv_len::$SEMI_CHR:)}$RESET"
    }

    # ———————————————————————————————————————————————— #
  }
}

# —— commands::magic () ————————————————————————————————————————————————————— #

function wh::commands::magic () { # <- wh::commands <- wh::process_input <- wh
  local pattern colour icon cmd_type

  # iterate through each of the patterns & compare the magic output to each one
  # this for loop is essentially just a deconstructed switch/case statement
  for pattern colour icon cmd_type in "${(@)COMMAND_TYPES}"; {
    if [[ "$magic_out" != $~pattern ]] continue

    # re-assemble the executable's descriptor - note: one of the patterns uses
    #  a capturing group, so we use `eval` here to handle the replacement
    eval "output_lines+='$colour$icon${colour:+$RESET} '\"$cmd_type\""
    # return after the first match
    return
  }
}

# —— commands::path () —————————————————————————————————————————————————————— #

function wh::commands::path () { # <- wh::commands <- wh::process_input <- wh

  local path_col="$CYN" under=
  # this statement is essentially asking whether this is the final path or not
  if [[ $#links -eq 0 || -n $realpath ]] path_col="$LBL" under="$UDL"

  if [[ $fmt_path == */* ]] {
    # find & format the command's `dirname`
    line+="$path_col$under${${fmt_path/#$HOME/~}%/*}${under:+$NOUDL}/"
  }

  # colour the command name based on whether its a link or an executable
  if (( is_exe )) { line+="$RED" } else { line+="$MAG" }

  # colour the command's `basename`
  line+="$under${fmt_path##*/}$RESET"
}

# ——————————————————————————————————————————————————————————————————————————— #
# ── ── error () ── ───────────────────────────────────────────────────────── #

function wh::error () { # <- ... <- wh
  local err=
  case "$1" {
    ( mult-cmd  ) err="multiple commands found: ${(j:,:)path_match}"     ;;
    ( type-err  ) err="unknown type $BKTIC${(*)type/%(e|)s}$BKTIC"       ;;
    ( no-input  ) err='must provide an input'                            ;;
    ( not-found ) err="$BKTIC$input$BKTIC not found"                     ;;
    ( option    ) err="unknown option $BKTIC$opt$BKTIC"                  ;;
    ( tabsize   ) err="invalid number: $BKTIC$u_tabsize$BKTIC"           ;;
    ( colour    ) err="unknown colour: $BKTIC$u_colour$BKTIC"            ;;
    ( cmd-btin  ) err='cannot set --cmd-only and --btin-only together'   ;;
    ( pager-err ) err="an issue occurred with $BKTIC$PAGER_CMD[1]$BKTIC" ;;
    ( *         ) err="$*"                                               ;;
  }

  echo -E - "$RED$ROOT_FUNCNAME$RESET: $err"

  return 0  # this function should always return success
} >&2  # everything this function outputs should go to `stderr`

# ——————————————————————————————————————————————————————————————————————————— #
# ——————————————————————————————————————————————————————————————————————————— #

# spell:ignoreRegexp /[gs]aliases\b/g
# spell:ignore nodim disb mult noudl nobld btin bktic precmds lessutfchardef
