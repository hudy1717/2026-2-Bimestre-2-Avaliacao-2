FROM elixir:1.19.7-otp-27

WORKDIR /app
COPY mix.exs .formatter.exs ./
COPY lib/ lib/
COPY test/ test/
RUN mix compile --warnings-as-errors

CMD ["mix", "demonstrar"]
