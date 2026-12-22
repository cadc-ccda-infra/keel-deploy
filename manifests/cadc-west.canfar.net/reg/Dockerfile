# OAI publish tree for CADC reg (/content in the reg container).
# Build and push separately, e.g. bucket.canfar.net/reg-oai-content:<tag>
#
#   docker build -t bucket.canfar.net/reg-oai-content:<tag> -f Dockerfile .
#
# Staging currently mounts a ConfigMap generated from content/ until the reg
# chart can run an init container (or image volume) to populate /content.
FROM scratch
COPY content/ /content/