# Two images: "dev" for compose.yml, "production" (last, the default) for Kamal

FROM ruby:4.0.10-alpine AS base
WORKDIR /app
# vips makes photo variants
RUN apk add --no-cache libpq postgresql-client tzdata vips

FROM base AS build
RUN apk add --no-cache build-base git libpq-dev yaml-dev vips-dev
COPY Gemfile Gemfile.lock ./

# --- Development ---
FROM build AS dev-gems
RUN bundle install

FROM base AS dev
COPY --from=dev-gems /usr/local/bundle /usr/local/bundle
COPY . .
EXPOSE 3000
CMD ["./bin/rails", "server", "-b", "0.0.0.0"]

# --- Production ---
FROM build AS production-build
ENV RAILS_ENV=production BUNDLE_WITHOUT=development:test BUNDLE_FROZEN=true
RUN bundle install && rm -rf /usr/local/bundle/cache
COPY . .
# No secrets needed here
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile && bundle exec bootsnap precompile -j 1 --gemfile app/ lib/

FROM base AS production
ENV RAILS_ENV=production BUNDLE_WITHOUT=development:test BUNDLE_FROZEN=true
RUN adduser -D -u 1000 rails
COPY --from=production-build /usr/local/bundle /usr/local/bundle
COPY --from=production-build /app /app
# The rest stays read-only
RUN mkdir -p db log storage tmp && chown -R rails:rails log storage tmp
USER rails
EXPOSE 80
ENTRYPOINT ["./bin/docker-entrypoint"]
# Thruster compresses and passes on to Puma
CMD ["./bin/thrust", "./bin/rails", "server"]
