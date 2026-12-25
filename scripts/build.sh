#!/usr/bin/env bash
# Assemble the whole site into dist/ for Firebase Hosting:
#   /                          this repo (portfolio page)
#   /stories/, /talks/         this repo (index pages for data stories and talks)
#   /stories/time/             built from briandaviddavidson/time-person-of-the-year
#                              (old paths like /time/ redirect here; see firebase.json)
#   /stories/nobel/            Next.js static export of briandaviddavidson/nobel-prize-winners
#   /stories/names/            Next.js static export of briandaviddavidson/baby-names
#   /stories/oscars/           Vite build of briandaviddavidson/best-picture
#   /stories/spelling-bee/     Vite build of briandaviddavidson/spelling-bee
#   /stories/redistricting/    Vite build of briandaviddavidson/redistricting (private repo,
#                              cloned over SSH; unlisted: no card, no sitemap entry)
#   /stories/cherry-blossoms/  Vite build of briandaviddavidson/cherry-blossoms (private for now,
#                              cloned over SSH; unlisted until its spring 2027 launch)
#   /stories/congress/         Vite build of briandaviddavidson/congress (private repo, cloned
#                              over SSH; unlisted: no card, no sitemap entry)
#   /stories/word/             Vite build of briandaviddavidson/word-of-the-year
#   /stories/housing/          Vite build of briandaviddavidson/public-housing (unlisted while
#                              its remaining charts are built: no card, no sitemap entry)
#   /stories/marvel/          Vite build of briandaviddavidson/marvel
#   /projections/, /git-and-github/, /d3-maptime/
#                              Maptime talk decks, from each repo's default branch
set -euo pipefail
cd "$(dirname "$0")/.."

# Silence the url.parse() deprecation notice that dependencies in the sub-builds print.
export NODE_OPTIONS="${NODE_OPTIONS:-} --no-deprecation"

OWNER=briandaviddavidson
OUT=dist
TALKS=(projections git-and-github d3-maptime)

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
rm -rf "$OUT"
mkdir -p "$OUT"

# Portfolio: an explicit list, so nothing else in the repo is published.
mkdir -p "$OUT/stories"
cp -R index.html 404.html favicon.ico apple-touch-icon.png site.webmanifest robots.txt sitemap.xml \
  Davidson_Thesis.pdf css js fonts images talks "$OUT"/
cp stories/index.html "$OUT/stories/"

# Cache-bust the stylesheet: it's cached for a day, so give each version its
# own URL. Otherwise a returning visitor can get new HTML with old CSS.
css_hash=$(shasum "$OUT/css/portfolio.css" | cut -c1-10)
sed -i.bak "s|css/portfolio.css\"|css/portfolio.css?v=$css_hash\"|" "$OUT/index.html" "$OUT/404.html" "$OUT/stories/index.html" "$OUT/talks/index.html"
rm -f "$OUT"/*.bak "$OUT"/stories/*.bak "$OUT"/talks/*.bak

for talk in "${TALKS[@]}"; do
  echo "Adding /$talk/"
  git clone -q --depth 1 "https://github.com/$OWNER/$talk.git" "$WORK/$talk"
  mkdir -p "$OUT/$talk"
  git -C "$WORK/$talk" archive HEAD | tar -x -C "$OUT/$talk"
done

echo "Building /stories/time/"
git clone -q --depth 1 "https://github.com/$OWNER/time-person-of-the-year.git" "$WORK/time"
# PUBLIC_URL sets the app's base path here, whatever `homepage` says in its package.json.
# The time repo has a harmless unmet @types/react peer warning; filter just that line.
(cd "$WORK/time" && yarn install --frozen-lockfile --silent 2> >(grep -v "unmet peer dependency" >&2) && PUBLIC_URL=/stories/time yarn -s build)
cp -R "$WORK/time/build" "$OUT/stories/time"

echo "Building /stories/nobel/"
git clone -q --depth 1 "https://github.com/$OWNER/nobel-prize-winners.git" "$WORK/nobel"
# The repo commits its processed data, so the build needs no network or keys; it
# exports a static site based at /stories/nobel/.
(cd "$WORK/nobel" && npm ci --silent --no-audit --no-fund && NEXT_PUBLIC_BASE_PATH=/stories/nobel npm run build --silent)
cp -R "$WORK/nobel/out" "$OUT/stories/nobel"

echo "Building /stories/names/"
git clone -q --depth 1 "https://github.com/$OWNER/baby-names.git" "$WORK/names"
# Same as Nobel: processed data is committed, so no network or keys are needed,
# and the export is based at /stories/names/.
(cd "$WORK/names" && npm ci --silent --no-audit --no-fund && NEXT_PUBLIC_BASE_PATH=/stories/names npm run build --silent)
cp -R "$WORK/names/out" "$OUT/stories/names"

echo "Building /stories/oscars/"
git clone -q --depth 1 "https://github.com/$OWNER/best-picture.git" "$WORK/oscars"
# Processed data, findings and provider logos are committed, so the build needs no
# network or keys. (Refresh streaming availability in that repo with npm run fetch-data.)
(
  cd "$WORK/oscars"
  npm ci --silent --no-audit --no-fund
  npx vite build --base /stories/oscars/ --outDir "$OLDPWD/$OUT/stories/oscars" --emptyOutDir --logLevel error
)

echo "Building /stories/spelling-bee/"
git clone -q --depth 1 "https://github.com/$OWNER/spelling-bee.git" "$WORK/spelling-bee"
# Processed data and findings are committed, so the build needs no network, Python or
# keys. The hometown map is optional: set SPELLING_BEE_MAPS_KEY (restricted to
# briandaviddavidson.com/stories/spelling-bee/*) and SPELLING_BEE_MAP_ID to use Google Maps;
# otherwise the page draws its SVG map.
(
  cd "$WORK/spelling-bee"
  npm ci --silent --no-audit --no-fund
  VITE_GOOGLE_MAPS_API_KEY="${SPELLING_BEE_MAPS_KEY:-}" \
  VITE_GOOGLE_MAPS_MAP_ID="${SPELLING_BEE_MAP_ID:-}" \
    npx vite build --base /stories/spelling-bee/ --outDir "$OLDPWD/$OUT/stories/spelling-bee" --emptyOutDir --logLevel error
)

echo "Building /stories/redistricting/"
# Private repo, so clone over SSH with your own GitHub credentials. Processed data
# is committed, so no network or data keys are needed. The Google map in chart 4 is
# optional: set REDISTRICTING_MAPS_KEY (restricted to briandaviddavidson.com/stories/redistricting/*)
# and REDISTRICTING_MAP_ID to enable it; otherwise the page draws its SVG map.
git clone -q --depth 1 "git@github.com:$OWNER/redistricting.git" "$WORK/redistricting"
(
  cd "$WORK/redistricting"
  npm ci --silent --no-audit --no-fund
  VITE_GOOGLE_MAPS_API_KEY="${REDISTRICTING_MAPS_KEY:-}" \
  VITE_GOOGLE_MAPS_MAP_ID="${REDISTRICTING_MAP_ID:-}" \
    npx vite build --base /stories/redistricting/ --outDir "$OLDPWD/$OUT/stories/redistricting" --emptyOutDir --logLevel error
)

echo "Building /stories/cherry-blossoms/"
# Private repo for now, so clone over SSH like redistricting. Processed data and
# findings are committed, so no network or keys are needed. Unlisted until launch
# (spring 2027): no card and no sitemap entry; shared by link only.
git clone -q --depth 1 "git@github.com:$OWNER/cherry-blossoms.git" "$WORK/cherry-blossoms"
(
  cd "$WORK/cherry-blossoms"
  npm ci --silent --no-audit --no-fund
  npx vite build --base /stories/cherry-blossoms/ --outDir "$OLDPWD/$OUT/stories/cherry-blossoms" --emptyOutDir --logLevel error
)

echo "Building /stories/congress/"
# Private repo, cloned over SSH like redistricting. Processed data and findings are
# committed, so no network or keys are needed. Unlisted: no card and no sitemap entry;
# shared by link only.
git clone -q --depth 1 "git@github.com:$OWNER/congress.git" "$WORK/congress"
(
  cd "$WORK/congress"
  npm ci --silent --no-audit --no-fund
  npx vite build --base /stories/congress/ --outDir "$OLDPWD/$OUT/stories/congress" --emptyOutDir --logLevel error
)

echo "Building /stories/word/"
git clone -q --depth 1 "https://github.com/$OWNER/word-of-the-year.git" "$WORK/word-of-the-year"
# Processed data and findings are committed, so the build needs no network or keys.
(
  cd "$WORK/word-of-the-year"
  npm ci --silent --no-audit --no-fund
  npx vite build --base /stories/word/ --outDir "$OLDPWD/$OUT/stories/word" --emptyOutDir --logLevel error
)

echo "Building /stories/housing/"
git clone -q --depth 1 "https://github.com/$OWNER/public-housing.git" "$WORK/public-housing"
# Processed data and findings are committed, so the build needs no network or keys.
# (HUD's data is refreshed in that repo; see its README.) Unlisted for now: no card
# and no sitemap entry while the remaining charts are built.
(
  cd "$WORK/public-housing"
  npm ci --silent --no-audit --no-fund
  npx vite build --base /stories/housing/ --outDir "$OLDPWD/$OUT/stories/housing" --emptyOutDir --logLevel error
)

echo "Building /stories/marvel/"
git clone -q --depth 1 "https://github.com/$OWNER/marvel.git" "$WORK/marvel"
# Processed data and findings are committed, so the build needs no network or keys.
(
  cd "$WORK/marvel"
  npm ci --silent --no-audit --no-fund
  npx vite build --base /stories/marvel/ --outDir "$OLDPWD/$OUT/stories/marvel" --emptyOutDir --logLevel error
)

# Give every story the shared top bar, reading line and end-of-story links.
echo "Adding the story top bar"
bar_css=$(shasum "$OUT/css/story-bar.css" | cut -c1-10)
bar_js=$(shasum "$OUT/js/story-bar.js" | cut -c1-10)
tags="<link rel=\"stylesheet\" href=\"/css/story-bar.css?v=$bar_css\"><script src=\"/js/story-bar.js?v=$bar_js\" defer></script>"
for story in time nobel names oscars spelling-bee word redistricting cherry-blossoms congress housing marvel; do
  page="$OUT/stories/$story/index.html"
  grep -q '</head>' "$page" || { echo "No </head> in $page" >&2; exit 1; }
  sed -i.bak "s|</head>|$tags</head>|" "$page"
  rm "$page.bak"
done

echo "Built $OUT/ ($(du -sh "$OUT" | cut -f1))"
