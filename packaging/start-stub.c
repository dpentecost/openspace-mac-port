/*
 * The executable of "OpenSpace Desktop.app" and "OpenSpace Dome.app" (P6a review, A2): a
 * compiled Mach-O, so the apps' main executable is not a script, which notarisation and
 * Gatekeeper are not documented to accept. It runs the app's own script,
 * Contents/Resources/start.sh (packaging/start-app.sh, filled in by make-bundle.sh), with
 * /bin/bash, by exec: nothing stays between the Dock and the script, and the script in turn
 * execs OpenSpace. Built by make-bundle.sh: clang -arch arm64 -mmacosx-version-min=<floor>.
 */
#include <libgen.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(void) {
    char exe[PATH_MAX];
    uint32_t size = sizeof(exe);
    char real[PATH_MAX];
    if (_NSGetExecutablePath(exe, &size) != 0 || realpath(exe, real) == NULL) {
        fprintf(stderr, "start: cannot find my own path\n");
        return 1;
    }
    /* real = <app>/Contents/MacOS/start; the script is <app>/Contents/Resources/start.sh */
    char macos[PATH_MAX];
    strncpy(macos, real, sizeof(macos) - 1);
    macos[sizeof(macos) - 1] = '\0';
    char script[PATH_MAX];
    snprintf(script, sizeof(script), "%s/../Resources/start.sh", dirname(macos));
    char* const argv[] = { "/bin/bash", script, NULL };
    execv("/bin/bash", argv);
    perror("start: exec /bin/bash");
    return 1;
}
