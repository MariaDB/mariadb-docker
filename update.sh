#!/usr/bin/env bash
set -Eeuo pipefail
#
# update.sh - generate the per-version image directories from the templates
#
# Combines the build recipe (Dockerfile*.template,
# docker-entrypoint.sh, healthcheck.sh, UBI support files) with release
# metadata from the MariaDB Downloads REST API, producing fully pinned
# <version>/ and <version>-ubi/ directories plus versions.json.
#
# Official Images require reproducible builds, so versions are resolved
# here and committed, never looked up at build time.
#
# From the API, per major version:
#   - latest X.Y.Z release   -> MARIADB_VERSION, archive repo URL
#   - release status         -> tag suffix (-rc, ...)
#   - support type           -> lts / latest aliases
#   (status and support type are read by generate-stackbrew-library.sh)
#
# Usage:
#   ./update.sh                  regenerate main/ and every major the API lists
#   ./update.sh 11.8 13.0-ubi    regenerate only these (directory must exist)
#
# Notes:
#   - Only existing directories are generated; create X.Y/ and X.Y-ubi/
#     to add a major. Old majors get version-specific tweaks in the
#     case block in update_version().
#   - main/ is the unreleased branch; its version is a label only
#     (development_version_real), the real packages come from the
#     REPOSITORY build-arg.
#   - The API omits superseded/EOL majors; a no-argument run skips those
#     directories and drops them from versions.json. Refresh them by name.
#
# Never edit the generated directories; edit the templates and rerun.
#

development_version=main
development_version_real=13.3

defaultSuite='resolute'
defaultSuiteUBI='ubi10-minimal'
declare -A suites=(
	[10.11]='jammy'
	['10.11-noble']='noble'
	[11.4]='noble'
	[11.8]='noble'
	[12.2]='noble'
	[12.3]='noble'
	['10.6-ubi']='ubi9-minimal'
	['10.11-ubi']='ubi9-minimal'
	['11.4-ubi']='ubi9-minimal'
	['11.8-ubi']='ubi9-minimal'
)

declare -A suffix=(
	['jammy']='ubu2204'
	['noble']='ubu2404'
	['resolute']='ubu2604'
)

#declare -A dpkgArchToBashbrew=(
#	[amd64]='amd64'
#	[armel]='arm32v5'
#	[armhf]='arm32v7'
#	[arm64]='arm64v8'
#	[i386]='i386'
#	[ppc64el]='ppc64le'
#	[s390x]='s390x'
#)

# For testing with https://downloads.dev.mariadb.org/rest-api
typeset -r DOWNLOADS_REST_API="https://downloads.mariadb.org/rest-api"

update_version()
{
	local dir=$version$ubi
	if [ ! -d "$dir" ]; then
		echo "Directory $dir missing"
		return
	fi
	echo "$version: $mariaVersion($ubi) ($releaseStatus)"

	if [ -z "$ubi" ]; then
		suite="${suites[$version]:-$defaultSuite}"
		fullVersion=1:${mariaVersion}+maria~${suffix[${suite}]}
	else
		suite="${suites[$dir]:-$defaultSuiteUBI}"
		fullVersion=$mariaVersion
		if [[ $version = 10.* ]]; then
			sed -e '/character-set-collations/d' docker.cnf > "$dir/docker.cnf"
		else
			sed -e '/collation-server/d' docker.cnf > "$dir/docker.cnf"
			if [[ $version != 11.4 ]]; then
				sed -i -e '/character-set-collations/d' "$dir/docker.cnf"
				sed -i -e '/character-set/d' "$dir/docker.cnf"
			fi
		fi
		# UBI clients can default to latin1 even on newer server versions.
		# Keep the client setting outside the server character-set filtering.
		sed -i -e '/^!includedir \/etc\/mysql\/mariadb.conf.d$/i\
[mariadb-client]\
default-character-set=utf8mb4\
' "$dir/docker.cnf"
		sed -e "s!%%MARIADB_VERSION%%!${fullVersion%-*}!" MariaDB-ubi.repo > "$dir"/MariaDB.repo
		cp openssl-fips.conf "$dir"
	fi

	if [[ $version = 10.[234]* ]]; then
		arches="amd64 arm64v8 ppc64le"
	else
		arches="amd64 arm64v8 ppc64le s390x"
	fi

	if [[ $suite = 'jammy' ]]; then
		tcmallocUbuntuPkgName="libtcmalloc-minimal4"
	else
		tcmallocUbuntuPkgName="libtcmalloc-minimal4t64"
	fi

	cp "Dockerfile${ubi}.template" "${dir}/Dockerfile"

	cp docker-entrypoint.sh healthcheck.sh "$dir/"
	chmod a+x "$dir"/healthcheck.sh
	sed -i \
		-e 's!%%MARIADB_VERSION%%!'"$fullVersion"'!g' \
		-e 's!%%MARIADB_VERSION_BASIC%%!'"$mariaVersion"'!g' \
		-e 's!%%MARIADB_MAJOR%%!'"${version%-ubi}"'!g' \
		-e 's!%%MARIADB_RELEASE_STATUS%%!'"$releaseStatus"'!g' \
		-e 's!%%MARIADB_SUPPORT_TYPE%%!'"$supportType"'!g' \
		-e 's!%%TCMALLOC_UBUNTU_PKG_NAME%%!'"$tcmallocUbuntuPkgName"'!g' \
		-e 's!%%SUITE%%!'"$suite"'!g' \
		-e 's!%%ARCHES%%! '"$arches"'!g' \
		"$dir/Dockerfile"

	sed -i \
		-e 's!%%MARIADB_VERSION_BASIC%%!'"$mariaVersion"'!g' \
		"$dir/docker-entrypoint.sh"

	if [ "$suite" = ubi9-minimal ]; then
		sed -i \
			-e 's!7D8D15CBFC4E62688591FB2633D98517E37ED158!FF8AD1344597106ECE813B918A3872BF3228467C!g' \
			-e 's!EPEL-10!EPEL-9!g' \
			-e 's!epel-release-latest-10!epel-release-latest-9!g' \
			-e 's!--enablerepo=epel --disablerepo=mariadb --releasever=10.1 !!' \
			"$dir/Dockerfile"
	elif [ "$suite" = ubi10-minimal ]; then
		sed -i \
			-e 's!reinstall!install!' \
			"$dir/Dockerfile"
	fi

	# Older clients can negotiate utf8mb3 by default, which breaks imports
	# containing four-byte UTF-8 characters. User option files can override
	# this default because they are read after the bundled configuration.
	case "$version" in
		10.11|11.4)
			if [ -z "$ubi" ]; then
				sed -i -e '/^# Issue #327 Correct order/i\
	printf "[mariadb-client]\\ndefault-character-set=utf8mb4\\n" > /etc/mysql/mariadb.conf.d/05-client-charset.cnf; \\
' "$dir/Dockerfile"
			fi
			;;
	esac

	# Start using the new executable names
	case "$version$ubi" in
		10.11*)
			sed -i -e 's/mariadb_upgrade_info/mysql_upgrade_info/' \
				-e '/--skip-ssl/d' \
				"$dir/docker-entrypoint.sh" "$dir/healthcheck.sh"
			sed -i -e 's/ && userdel.*//' \
				-e '/purge and re-create/{
					n
					s/;/ \/etc\/mysql\/mariadb.conf.d\/50-mysqld_safe.cnf;/}' \
				-e 's/-galera//' \
				"$dir/Dockerfile"
			;;
		11*-ubi)
			sed -i -e '/microdnf.*openssl/d' \
				"$dir/Dockerfile"
			;&
		11.4|11.8)
			sed -i -e 's/-galera//' \
				"$dir/Dockerfile"
			;;
		*)
			;&
	esac

	if [ -n "$ubi" ]; then
		base=redhat/$suite
	else
		base=ubuntu:$suite
	fi
	# Add version to versions.json
	versionJson="$(jq -e \
		--arg milestone "${version%%-*}" --arg milestoneversion "${version}${ubi}" --arg version "$mariaVersion" --arg fullVersion "$fullVersion" --arg releaseStatus "$releaseStatus" --arg supportType "$supportType" --arg base "$base" --arg arches "${arches# }" \
		'.[$milestoneversion] = {"milestone": $milestone, "version": $version, "fullVersion": $fullVersion, "releaseStatus": $releaseStatus, "supportType": $supportType, "base": $base, "arches": $arches|split(" ")}' versions.json)"
	printf '%s\n' "$versionJson" > versions.json
}

update_version_array()
{
	c0=$(( $1 - 2 ))
	c1=$(( $1 - 1 ))
	version=${release[$c0]}
	if [ ! -d "$version" ]; then
		echo >&2 "warning: no rule for $version"
		return
	fi
	mariaversion

	releaseStatus=${release[$c1]}

	case "$releaseStatus" in
		Preview | Alpha | Beta | Gamma | RC | Stable ) ;; # sanity check
		*) echo >&2 "error: unexpected 'release status' value for $mariaVersion: $releaseStatus"; ;;
	esac

	supportType=$2

	update_version
	ubi=-ubi update_version

	# Variant directories of this major (e.g. 10.11-noble)
	local variant
	for variant in "${version}"-*/; do
		variant="${variant%/}"
		[[ -d "${variant}" && "${variant}" != *-ubi ]] || continue
		version="${variant}" update_version
	done
}

mariaversion()
{
	# version hacks because our $DOWNLOADS_REST_API
	# seems to never be right on release and has unfinshed support
	# for rolling release versions.
	#if [ "$version" = 11.4 ]; then
	#	mariaVersion=11.4.7;
	#	return
	#fi
	mariaVersion=$(curl -fsSL "$DOWNLOADS_REST_API/mariadb/${version%-*}" \
		| jq -r 'first(.releases[] | .release_id | select(. | test("[0-9]+.[0-9]+.[0-9]+$")))')
	mariaVersion=${mariaVersion//\"}
}

all()
{
	printf '%s\n' "{}" > versions.json

	readarray -O 0 -c 3 -C update_version_array -t release <<< "$(curl -fsSL "$DOWNLOADS_REST_API/mariadb/" \
		| jq -r '.major_releases[] | [ .release_id ], [ .release_status ], [ .release_support_type ]  | @tsv')"
}

in_development()
{
	releaseStatus=Alpha
	supportType=Unknown
	version=$development_version
	mariaVersion=${development_version_real}.0
	update_version
}


if [ $# -eq 0 ]; then
	ubi=
	in_development
	ubi=-ubi in_development
	all
	exit 0
fi

versions=( "$@" )

for version in "${versions[@]}"; do
	version="${version%/}"
	if [ "${version#*-}" = "ubi" ]; then
		ubi=-ubi
		version=${version%-ubi}
	else
		ubi=
	fi

	if [ "${version%-*}" == $development_version ]; then
		in_development
		continue
	fi
	if [ ! -d "$version" ]; then
		version=${version%.[[:digit:]]*}
	else
		mariaversion
	fi
	readarray -t release <<< "$(curl -fsSL "$DOWNLOADS_REST_API/mariadb/" \
		| jq -r --arg version "${version%-*}" '.major_releases[] | select(.release_id == $version) | [ .release_status ] , [ .release_support_type ] | @tsv')"

	case "$version" in
	11.7)
		releaseStatus=${release[0]:-Stable}
		supportType=${release[1]:-Short Term Support}
		;;
        11.6)
		releaseStatus=${release[0]:-Stable}
		supportType=${release[1]:-Short Term Support}
		;;
	*)
		releaseStatus=${release[0]:-Unknown}
		supportType=${release[1]:-Unknown}
		;;
	esac

	update_version
done
