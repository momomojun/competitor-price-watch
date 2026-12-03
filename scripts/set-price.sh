#!/usr/bin/env bash
# Demo helper: change the price and stock status on the simulated competitor page.
#   ./scripts/set-price.sh 67.00            # drop the price to $67.00
#   ./scripts/set-price.sh 67.00 out        # ...and mark it out of stock
#   ./scripts/set-price.sh 89.99 in         # back to the original price, in stock
set -euo pipefail

PRICE="${1:?usage: set-price.sh <price> [in|out]}"
STOCK="${2:-in}"
[[ "$PRICE" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]] || { echo "price must look like 67 or 67.00" >&2; exit 1; }

PAGE="$(cd "$(dirname "$0")/.." && pwd)/fake-shop/index.html"

# Update both the visible price and the schema.org structured data price
sed -i -E \
  -e "s#(<span id=\"price\">)\\\$[0-9.]+(</span>)#\\1\\\$${PRICE}\\2#" \
  -e "s#(\"price\": \")[0-9.]+(\")#\\1${PRICE}\\2#" \
  "$PAGE"

case "$STOCK" in
  in)  sed -i -E -e 's#schema.org/OutOfStock#schema.org/InStock#' \
                 -e 's#(<span id="stock">)[^<]+#\1In stock#' "$PAGE" ;;
  out) sed -i -E -e 's#schema.org/InStock#schema.org/OutOfStock#' \
                 -e 's#(<span id="stock">)[^<]+#\1Out of stock#' "$PAGE" ;;
  *)   echo "stock must be 'in' or 'out'" >&2; exit 1 ;;
esac

echo "Competitor page now: \$${PRICE}, stock=${STOCK}"
grep -oE '<span id="(price|stock)">[^<]+' "$PAGE" | sed 's/<span id="//; s/">/: /'
