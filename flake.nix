{
    inputs =
        {
            sequential.url = "github:AFnRFCb7/404a4e0b-3126-4dcc-a59b-5590bc5917f6" ;
            write-shell-json-application.url = "github:AFnRFCb7/75785aa4-b09d-4224-92b3-f4ac9616efa2" ;
        } ;
    outputs =
        { self , sequential , write-shell-json-application } :
            {
                lib =
                    { input ? x : x , output ? x : x } :
                        let
                            check =
                                system : runNixOSTest : { remote , scratch , target } @arguments : { expected , message , success , origin-setup , work-setup } :
                                    runNixOSTest
                                        {
                                            name = "check" ;
                                            nodes.client =
                                                { config , pkgs , ... } :
                                                    {
                                                        config =
                                                            {
                                                                environment.systemPackages =
                                                                    [
                                                                        (
                                                                            pkgs.writeShellApplication
                                                                                {
                                                                                    name = "scratch" ;
                                                                                    runtimeInputs = [ config.sequential.packages.setup pkgs.coreutils pkgs.diffutils pkgs.git ] ;
                                                                                    text =
                                                                                        ''
                                                                                            sequential
                                                                                            ORIGIN="$( mktemp --directory )"
                                                                                            cd "$ORIGIN"
                                                                                            git init
                                                                                            git config user.email "tester@tester"
                                                                                            git config user.name "tester"
                                                                                            ${ pkgs.writeShellApplication { name = "setup" ; runtimeInputs = [ pkgs.coreutils pkgs.git ] ; text = origin-setup ; } }/bin/setup
                                                                                            WORK="$( mktemp --directory )"
                                                                                            cd "$WORK"
                                                                                            git init
                                                                                            git config user.email "tester@tester"
                                                                                            git config user.name "tester"
                                                                                            git remote add "${ remote }" "$ORIGIN"
                                                                                            ${ pkgs.writeShellApplication { name = "setup" ; runtimeInputs = [ pkgs.coreutils pkgs.git ] ; text = work-setup ; } }/bin/setup
                                                                                            git config alias.scratch "!${ config.scratch arguments }/bin/scratch"
                                                                                            git config core.editor "sh -c 'cat ${ builtins.toFile "message" ( builtins.toString message ) }' --"
                                                                                            git scratch
                                                                                            EXPECTED_COMMIT_MESSAGE="$( cat ${ builtins.toFile "message" ( builtins.toString message ) } )"
                                                                                            OBSERVED_COMMIT_MESSAGE="$( git log -1 --format=%B )"
                                                                                            if [[ "$EXPECTED_COMMIT_MESSAGE" != "$OBSERVED_COMMIT_MESSAGE" ]]
                                                                                            then
                                                                                                echo wrong message >&2
                                                                                                exit 9
                                                                                            fi
                                                                                            BRANCH="$( git rev-parse --abbrev-ref HEAD )"
                                                                                            if [[ "$BRANCH" != "${ expected }" ]]
                                                                                            then
                                                                                                echo unexpected branch >&2
                                                                                                exit 9
                                                                                            fi
                                                                                            STATUS="$( git status --porcelain )" || exit 9
                                                                                            if [[ -n "$STATUS" ]]
                                                                                            then
                                                                                                echo not clean >&2
                                                                                                exit 9
                                                                                            fi
                                                                                        '' ;
                                                                                }
                                                                        )
                                                                    ] ;
                                                            } ;
                                                        imports = [ implementation ] ;
                                                    } ;
                                            testScript =
                                                ''
                                                    client.wait_for_unit("multi-user.target")
                                                    client.${ if success then "succeed" else "fail" }("scratch")
                                                '' ;
                                        } ;
                            implementation =
                                { lib , pkgs , ... } @module :
                                    let
                                        identified = input module ;
                                        in
                                            with identified ;
                                                {
                                                    config.scratch =
                                                        { remote , scratch , target } :
                                                            config.write-shell-json-application
                                                                {
                                                                    name = "scratch" ;
                                                                    output = true ;
                                                                    runtimeInputs = [ config.sequential.packages.use pkgs.coreutils pkgs.git ] ;
                                                                    text =
                                                                        ''
                                                                            UNTRACKED="$( git ls-files --others --exclude-standard )" || exit 9
                                                                            if [[ -n "$UNTRACKED" ]]
                                                                            then
                                                                                echo "Working tree is not clean; aborting." >&2
                                                                                exit 1
                                                                            fi
                                                                            STATUS="$( git status --porcelain )" || exit 9
                                                                            if [[ -n "$STATUS" ]]
                                                                            then
                                                                                git commit -a --verbose
                                                                            fi
                                                                            SEQUENTIAL="$( sequential )"
                                                                            git switch --create "${ scratch }$SEQUENTIAL"
                                                                            git fetch "${ remote }" "+${ target }:refs/remotes/${ remote }/${ target }"
                                                                            git rebase "${ remote }/${ target }"
                                                                        '' ;
                                                                } ;
                                                    imports  = [ ( sequential.lib { } ).implementation ( write-shell-json-application.lib { } ).implementation ] ;
                                                    options.scratch = lib.mkOption { type = lib.types.functionTo lib.types.package ; } ;
                                                } ;
                            in
                                {
                                    check = check ;
                                    checks =
                                        system : runNixOSTest :
                                            {
                                                fast-forward =
                                                    let
                                                        origin-setup =
                                                            ''
                                                                git switch --create main
                                                                echo 144 > 161
                                                                git add 161
                                                                git commit -m "" --allow-empty-message
                                                            '' ;
                                                        work-setup =
                                                            ''
                                                                git fetch origin main
                                                                git switch --create work origin/main
                                                                echo 136 > 161
                                                            '' ;
                                                        in check system runNixOSTest { remote = "origin" ; scratch = "scratch/" ; target = "main" ; } { expected = "scratch/0000000000000000" ; message = 109 ; origin-setup = origin-setup ; success = true ; work-setup = work-setup ; } ;
                                                no-fast-forward =
                                                    let
                                                        origin-setup =
                                                            ''
                                                                git switch --create main
                                                                echo 129 > 154
                                                                git add 154
                                                                git commit -m "" --allow-empty-message
                                                            '' ;
                                                        work-setup =
                                                            ''
                                                                git switch --orphan work
                                                                echo 191 > 154
                                                                git add 154
                                                                git commit -m "conflict"
                                                            '' ;
                                                        in check system runNixOSTest { remote = "origin" ; scratch = "scratch/" ; target = "main" ; } { expected = "scratch/0000000000000000" ; message = 176 ; origin-setup = origin-setup ; success = false ; work-setup = work-setup ; } ;
                                            } ;
                                    implementation = output implementation ;
                                } ;
            } ;
}