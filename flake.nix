{
    inputs = { sequential.url = "github:AFnRFCb7/404a4e0b-3126-4dcc-a59b-5590bc5917f6" ; } ;
    outputs =
        { self , sequential } :
            {
                lib =
                    { input ? x : x , output ? x : x } :
                        let
                            check =
                                system : runNixOSTest : { remote , scratch , target } @arguments : { expected , ignore , setup } :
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
                                                                                    name = "baseline" ;
                                                                                    runtimeInputs = [ pkgs.coreutils pkgs.diffutils pkgs.git ] ;
                                                                                    text =
                                                                                        ''
                                                                                            ORIGIN="$( mktemp --directory )"
                                                                                            cd "$ORIGIN"
                                                                                            git init
                                                                                            git config user.email "tester@tester"
                                                                                            git config user.name "tester"
                                                                                            ${ pkgs.writeShellApplication { name = "setup" ; runtimeInputs = [ pkgs.coreutils pkgs.git ] ; text = setup ; } }/bin/setup
                                                                                            WORK="$( mktemp --directory )"
                                                                                            cd "$WORK"
                                                                                            git init
                                                                                            git config user.email "tester@tester"
                                                                                            git config user.name "tester"
                                                                                            git remote add "${ remote }" "$ORIGIN"
                                                                                            git config alias.baseline "!${ config.baseline arguments }/bin/baseline"
                                                                                            git baseline
                                                                                            diff --exclude=.git ${ builtins.concatStringsSep " " ( builtins.map ( value : "--exclude=${ lib.escapeShellArg value }" ) ignore ) } --recursive --unified "${ expected }" .
                                                                                            BRANCH="$( git rev-parse --abbrev-ref HEAD)"
                                                                                            if [[ "$BRANCH" != "${ scratch }0000000000000000" ]]
                                                                                            then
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
                                                    client.succeed("scratch")
                                                '' ;
                                        } ;
                            implementation =
                                { lib , pkgs , ... } @module :
                                    let
                                        identified = input module ;
                                        in
                                            with identified ;
                                                {
                                                    imports  = [ ( sequential.lib { } ).implementation ] ;
                                                    options.scratch =
                                                        { remote , target } :
                                                            pkgs.writeShellApplication
                                                                {
                                                                    name = "scratch" ;
                                                                    runtimeInputs = [ pkgs.coreutils pkgs.git ] ;
                                                                    text =
                                                                        ''
                                                                            UNTRACKED="$( git ls-files --others --exclude-standard )" || exit 9
                                                                            if [[ -n "$UNTRACKED" ]]
                                                                            then
                                                                                echo "Working tree is not clean; aborting." >&2
                                                                                exit 1
                                                                            fi
                                                                            git commit -a --verbose
                                                                            if ! git fetch "${ remote }" "+${ target }:refs/remotes/${ remote }/${ target }" > /dev/null 2>&1
                                                                            then
                                                                                git switch --orphan "${ target }"
                                                                                git commit --m "" --allow-empty --allow-empty-message
                                                                                git push "${ remote }" "${ target }"
                                                                            fi
                                                                            git rebase "${ remote }/${ target }"
                                                                        '' ;
                                                                } ;
                                                } ;
                            in
                                {
                                    check = check ;
                                    checks =
                                        system : runNixOSTest :
                                            {
                                                no-repository = check system runNixOSTest { remote = "origin" ; scratch = "scratch/" ; target = "main" ; } { expected = ./checks/no-repository ; ignore = [ ] ; setup = "" ; } ;
                                                repository =
                                                    let
                                                        setup =
                                                            ''
                                                                git switch --create main
                                                                echo 170 > 139
                                                                git add 139
                                                                git commit -m "" --allow-empty-message
                                                            '' ;
                                                        in check system runNixOSTest { remote = "origin" ; scratch = "scratch/" ; target = "main" ; } { expected = ./checks/repository ; ignore = [ "ignore" ] ; setup = setup ; } ;
                                            } ;
                                    implementation = output implementation ;
                                } ;
            } ;
}