# Bundle smoke image (PDR-0005, level 3): installs the candidate apip-plugins
# bundle on veecode/kong the way ADR-0011 has the APIP image build do it, a
# builder stage running luarocks, then copies the Lua tree into a clean image.

ARG APIP_VERSION

FROM veecode/kong:${APIP_VERSION} AS builder
USER root
RUN microdnf install -y --nodocs git unzip && microdnf clean all
COPY install-bundle.sh /install-bundle.sh
COPY candidate/ /candidate/
RUN /install-bundle.sh /candidate

FROM veecode/kong:${APIP_VERSION}
COPY --from=builder /usr/local/share/lua/5.1 /usr/local/share/lua/5.1
COPY --from=builder /usr/local/lib/lua/5.1 /usr/local/lib/lua/5.1
COPY --from=builder /usr/local/lib/luarocks /usr/local/lib/luarocks
COPY --from=builder /apip-plugins.txt /apip-plugins.txt
