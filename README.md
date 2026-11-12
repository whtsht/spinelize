# Spinelize

An unofficial converter that rewrites Ruby programs into the subset of Ruby that
[Spinel](https://github.com/matz/spinel) can compile.

## Usage

```sh
spinelize convert app.rb -o app_converted.rb
spinel app_converted.rb -o app
```

## Development

```sh
bundle install
bundle exec rake
```
