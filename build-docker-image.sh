#!/bin/sh

docker build \
    --build-arg V_REF=master \
    -t vbuilder:alpine3.24 .