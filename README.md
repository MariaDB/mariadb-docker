# Docker Library Official Image for MariaDB

This is the Git repository of the [Docker Library "Official Image"](https://github.com/docker-library/official-images#what-are-official-images) for [`mariadb`](https://hub.docker.com/_/mariadb/).

**Maintained by: the [MariaDB Foundation and Community](https://mariadb.org)**

## FAQ

### How do I use this MariaDB image?

See [the Docker Hub page](https://hub.docker.com/_/mariadb/) for the full README on how to use this container image.

### Why does the healthcheck fail after restoring a data directory?

The default healthcheck uses credentials stored in `.my-healthcheck.cnf` in the
data directory. A restore must preserve both this file and the matching
database account. If the client reports that the config is world-writable,
it ignores the file and may try connecting as root without a password.

Check the file's ownership and permissions inside the container. Restore the
original ownership and restrict access to the account running the healthcheck
(for example, mode 600 when it owns the file). For network volumes, check the
volume's UID and permission mapping as well.

If the healthcheck account or config is missing, see the
[`MARIADB_AUTO_UPGRADE` documentation](https://mariadb.com/docs/server/server-management/automated-mariadb-deployment-and-administration/docker-and-mariadb/mariadb-server-docker-official-image-environment-variables)
before recreating the healthcheck credentials. Use a consistent database
backup when restoring the data directory.

### How do I reset my database password?

[One useful way](https://github.com/MariaDB/mariadb-docker/issues/365#issuecomment-816367940) to do this is to create an `initfile.sql` file that contains (to cover all bases) something like the following:

```sql
CREATE USER IF NOT EXISTS root@localhost IDENTIFIED BY 'thisismyrootpassword';
SET PASSWORD FOR root@localhost = PASSWORD('thisismyrootpassword');
GRANT ALL ON *.* TO root@localhost WITH GRANT OPTION;
CREATE USER IF NOT EXISTS root@'%' IDENTIFIED BY 'thisismyrootpassword';
SET PASSWORD FOR root@'%' = PASSWORD('thisismyrootpassword');
GRANT ALL ON *.* TO root@'%' WITH GRANT OPTION;
CREATE USER IF NOT EXISTS myuser@'%' IDENTIFIED BY 'thisismyuserpassword';
SET PASSWORD FOR myuser@'%' = PASSWORD('thisismyuserpassword');
CREATE DATABASE IF NOT EXISTS mydatabasename;
GRANT ALL ON mydatabasename.* TO myuser@'%';
```

Adjust *myuser* and *mydatabasename* as applicable.

Run with:
```shell
[docker|podman] run --volume [path-of-initfile.sql]:/docker-entrypoint-initdb.d --volume [data]:/var/lib/mysql --init-file=/docker-entrypoint-initdb.d/initfile.sql
```

After this run, the changes are made and future runs can be made as you did them before.

### I see a change merged here that hasn't shown up on Docker Hub yet?

For more information about the full official images change life-cycle, see [the "An image's source changed in Git, now what?" FAQ entry](https://github.com/docker-library/faq#an-images-source-changed-in-git-now-what).

For outstanding `mariadb` image Pull Requests (PRs), check [PRs with the "library/mariadb" label on the official-images repository](https://github.com/docker-library/official-images/labels/library%2Fmariadb). For the current "source of truth" for [`mariadb`](https://hub.docker.com/_/mariadb/), see [the `library/mariadb` file in the official-images repository](https://github.com/docker-library/official-images/blob/master/library/mariadb).

### Why don't you provide an Alpine-based image?

In order to provide our users with the most stable image possible, we only create container images from packages directly from MariaDB, and not distribution packages. This is partially from the [repeatability criteria](https://github.com/docker-library/official-images#repeatability) of Docker Library, but it's mainly due to the stability of the image being dependent on it being tested using [CI](https://buildbot.mariadb.org/) prior to release. As MariaDB doesn't test in an [Alpine Linux](https://alpinelinux.org) environment, or against [musl libc](https://musl.libc.org/) on which Alpine is based, we cannot in good conscience deliver an untested implementation. This may change in the future.

There have been unexpected behaviours and bugs reported against MariaDB for musl-based interfaces against architectures that MariaDB simply isn't tested on. MariaDB Server developers find it hard to test, diagnose and fix bugs against those environments. While Alpine Linux is a beautiful Linux distribution, the level of MariaDB testing from this, or any distribution, falls short of what we want to provide our users.

Musl's [key principles](https://musl.libc.org/about.html) favor simplicity and size over performance, and there are aspects of MariaDB that are highly dependent on the performance of the libc functions, particularly the ones highly optimized in glibc by architecture developers for optimal performance. A future consideration of musl for container images will require benchmarking to ensure that we are offering our users a non-degraded performance.

[LinuxServer.io](https://fleet.linuxserver.io/image?name=linuxserver/mariadb) offers an Alpine Linux-based MariaDB if you still want this. However, it is less supported by MariaDB Server developers or not supported in this community.

### An Alpine Linux image would be smaller, right?

Yes, by probably less than 100M. MariaDB is a database where a basic data directory exceeds this difference. We aren't going to sacrifice performance and reliability to save a comparatively small amount of storage.

### I'd like the MariaDB on Architecture X?

To support MariaDB on a new architecture, it needs to be tested in CI against this architecture before release. Please search [MariaDB JIRA](https://jira.mariadb.org) and create a Task requesting the architecture or vote/watch on an existing issue. The votes/watcher numbers on the issues are used to prioritize work. If accepted due to popular demand, the CI against this architecture will result in packages that can used in the container manifest in the same way as the current supported architectures.

But Alpine/Debian/Disto X supports this already? Sorry, we aren't going to compromise the quality of this container by providing less tested images on any architecture.


## Getting Help

If you need help with MariaDB Containers, the [MariaDB Containers](https://mariadb.com/docs/server/server-management/automated-mariadb-deployment-and-administration/docker-and-mariadb) section of the MariaDB Documentation contains lots of helpful info. Also see the [Getting Help with MariaDB](https://mariadb.com/docs/general-resources/community/community/faq/getting-help-with-mariadb) article.

## Reporting a Bug / Feature Request

If you run into any bugs or have ideas on new features you can file bug reports and feature requests on the [MariaDB JIRA](https://jira.mariadb.org) instance. File them under the "MDEV" project and "Docker" component to make sure it goes to the correct people.

## Contributing a Bug Fix / Feature Request

Contributing changes involves [creating a pull request](https://docs.github.com/en/articles/creating-a-pull-request).

If you are considering submitting a feature or pull request, be sure to check out the [Review Guidelines](https://github.com/docker-library/official-images#review-guidelines) for some helpful information.

The development of the container image here aims to provide complete backwards compatibility for existing users. If there is a case where the container previously started and behaved in a certain way, after your change, it should, under the same circumstances, behave in the same way.

Please update the tests to verify the behaviour of your bug fix or feature request in the [.test](https://github.com/MariaDB/mariadb-docker/tree/master/.test) directory by extending [run.sh](https://github.com/MariaDB/mariadb-docker/blob/master/.test/run.sh) and including supporting files. Tests here run on [GitHub Actions](https://github.com/MariaDB/mariadb-docker/actions) and also in [Buildbot](https://buildbot.mariadb.org/) (Soon) so please avoid adding uncommon dependencies to running a test if possible. If additional dependencies are needed, please check for their existence and skip the test if this isn't available.

Changes to the Dockerfile should be done at the top level [Docker.template](https://github.com/MariaDB/mariadb-docker/blob/master/Dockerfile.template) and entrypoint changes in [entrypoint.sh](https://github.com/MariaDB/mariadb-docker/blob/master/docker-entrypoint.sh). Run [update.sh](https://github.com/MariaDB/mariadb-docker/blob/master/update.sh) to propagate these changes to the major version (10.X) folders underneath.

### Coding Conventions

Please write code in a similar style to what is already there. Use tab indents on the entrypoint script.

`_xxx` functions are intended for internal use and may be changed in the future. If you write a shell function that might be useful to a `/docker-entrypoint-initdb.d` script to use, prefix it with `docker_` and it will be considered a stable script interface.

If you need a change to occur in a specific major version only, change the `update.sh` script to ensure that its `Dockerfile` / `docker-entrypoint.sh` generates version-specific changes.

#### Branches

There are two permanent branches:
* master - changes that work with the currently released MariaDB packages go here.
* next - changes that work with currently unreleased MariaDB code changes, including unreleased MariaDB versions.

The "next" branch may be merged with master occasionally and will be used in the [buildbot testing](https://buildbot.mariadb.org/#/builders/amd64-rhel8-dockerlibrary).

### Testing Changes

To build, you can use [docker build](https://docs.docker.com/engine/reference/commandline/build/), [buildah bud](https://buildah.io/), [podman build](http://docs.podman.io/en/latest/markdown/podman-build.1.html) or any other container tool that understands Dockerfiles.

Run all tests:
```
.test/run.sh <container hash/tag>
```

Run a single test by name (without the `test_` prefix):
```
.test/run.sh <image> <test_name...>
```

List all available tests:
```
.test/run.sh --list
```

Use `-v` / `--verbose` for full trace output.

The key aspect is that the script should error returning a non-zero exit code if the test fails.

#### Adding a New Test

The test suite lives under `.test/` with the following structure:

| Path | Purpose |
|------|---------|
| `run.sh` | Test runner; defines `TEST_ORDER` (the list and execution order of all tests) |
| `lib.sh` | Shared helper functions sourced by the runner |
| `tests/*.sh` | Test files containing `test_*` functions, grouped by topic |
| `initdb.d/` | SQL / shell scripts used by init tests |
| `encryption/`, `encryption_conf/`, `initenc/` | Fixtures for encryption tests |
| `tls/` | TLS configuration fixtures |

To add a new test, follow these steps:

1. **Create the test function** — add a `test_<name>` function in the appropriate file under `.test/tests/` (or create a new `.sh` file if your test covers a new topic). Each file is sourced by `run.sh` automatically. Include a header comment and do not make the file executable on its own:

```bash
#!/bin/bash
# Tests for <topic>
# Sourced by run.sh — do not execute directly
# shellcheck disable=SC2154

test_my_new_feature() {
	echo -e "Test: description of what is being tested\n"

	runandwait -e MARIADB_ROOT_PASSWORD=secret "${image}"
	result=$(mariadbclient -u root -psecret -e 'SELECT 1')
	[ "$result" = "1" ] || die "expected 1, got $result"
	killoff
}
```

2. **Register the test** — append your test name (without the `test_` prefix) to the `TEST_ORDER` array in `.test/run.sh`:

```bash
TEST_ORDER=(
	# ... existing tests ...
	my_new_feature
)
```

3. **Add supporting files** if needed — place SQL scripts, config files, or other fixtures in the appropriate `.test/` subdirectory (e.g. `initdb.d/`, `tls/`).

#### Key Helper Functions (from `lib.sh`)

| Function | Description |
|----------|-------------|
| `runandwait [-e ENV=val ...] <image> [args]` | Start a container and wait until MariaDB is accepting connections. Sets the global `$cid` variable. |
| `killoff` | Stop and remove the current container (and any master/network). Always call this at the end of your test. |
| `die <message>` | Print container logs for debugging, clean up, and exit with an error. Use this for assertion failures. |
| `mariadbclient [args]` | Run the `mariadb` client inside the running container (via socket). |
| `mariadbclient_tcp [args]` | Run the `mariadb` client inside the running container over TCP (`--protocol tcp`). |

#### Tips

* Tests must be self-contained: start a container, verify, then `killoff`.
* Use `die` for failures — it dumps container logs before exiting, making debugging easy.
* To skip a test conditionally (e.g. architecture-specific), `echo` a skip message and `return 0`.
* If your test needs additional system dependencies, check for their existence and skip gracefully if they are not available.
* Use [shellcheck](https://github.com/koalaman/shellcheck) to avoid code smells.

### Git Commits

Commit messages should describe why this change is occurring, what problem it is solving, and if the solution isn't immediately obvious, some rationale as to why it was implemented in its current form. 

If you are making multiple independent changes please create separate pull requests per change.

If the changes are a number of distinct steps, a commit per logical progression would be appreciated.

It is preferred if you commit the changes to the major version directories generated by `update.sh` in a separate commit. This way, if you need to rebase on the latest version, this commit can be amended, and the code changes are easy to read and review.

### Bug Fixes

Bug fixes are most welcome and should include a full description of the problem being fixed in the commit message.

### Feature Requests

Before investing too much time in a feature request, please discuss its use on a [JIRA issue](https://jira.mariadb.org), a [github issue](https://github.com/MariaDB/mariadb-docker/issues), or with someone on [Zulip](https://mariadb.zulipchat.com/#narrow/stream/118759-general) (create a New Topic).

After a feature is written, please help get it used by improving the documentation to detail how to use the newly added feature.

## Releasing

Maintainers publishing new MariaDB versions: see [RELEASING.md](RELEASING.md) for how images are released and where they are built (Docker Library, GitHub CI, Buildbot).

## Improving the Documentation

The [full image description on Docker Hub](https://hub.docker.com/_/mariadb/) is generated/maintained over in [the docker-library/docs repository](https://github.com/docker-library/docs), specifically in [the `mariadb` directory](https://github.com/docker-library/docs/tree/master/mariadb).

To change the documentation, please contribute a [pull request](https://github.com/docker-library/docs/pulls) or [issue](https://github.com/docker-library/docs/issues) against the [Docker Library docs repository](https://github.com/docker-library/docs).


## Current CI Status

[![build status badge](https://img.shields.io/github/workflow/status/MariaDB/mariadb-docker/GitHub%20CI/master?label=GitHub%20CI)](https://github.com/MariaDB/mariadb-docker/actions?query=workflow%3A%22GitHub+CI%22+branch%3Amaster)

[![Buildbot of latest MariaDB](https://img.shields.io/badge/dynamic/json?label=buildbot%20CI%20upstream&query=$.builds[0].state_string&url=https%3A%2F%2Fbuildbot.mariadb.org%2Fapi%2Fv2%2Fbuilders%2Famd64-rhel8-dockerlibrary%2Fbuilds%3Flimit%3D1%26order%3D-number)](https://buildbot.mariadb.org/#/builders/amd64-rhel8-dockerlibrary)

| Docker Library Official Images CI Status (released changes) |

[![put-shared build status badge](https://img.shields.io/jenkins/s/https/doi-janky.infosiftr.net/job/put-shared/job/light/job/mariadb.svg?label=put-shared)](https://doi-janky.infosiftr.net/job/put-shared/job/light/job/mariadb/)
(3 hr based timer - after release, check the last job that includes commits that include MariaDB).
