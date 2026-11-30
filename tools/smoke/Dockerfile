# Bundle smoke install (PDR-0005, level 3). BASE_IMAGE is the `base` stage of
# docker-kong's Dockerfile.plugins.rhel10: the Kong RPM, git, unzip and
# apip-plugins-install. The output is the plugin tree the APIP images copy
# (tree/), the Kong plugin names in the set (apip-plugins.txt) and the bundle
# version (apip-plugins.version).

ARG BASE_IMAGE

FROM ${BASE_IMAGE} AS install
COPY install-bundle.sh /install-bundle.sh
COPY candidate/ /candidate/
RUN /install-bundle.sh /candidate

FROM scratch
COPY --from=install /out/ /tree/
COPY --from=install /apip-plugins.txt /apip-plugins.txt
COPY --from=install /apip-plugins.version /apip-plugins.version
