FROM ruby:4.0.2-alpine3.23

WORKDIR /app

COPY Gemfile ./
# The tests are not run in the image.
ENV BUNDLE_WITHOUT=test
RUN bundle install

COPY generator.rb port_range.rb ./

CMD ["ruby", "generator.rb"]
