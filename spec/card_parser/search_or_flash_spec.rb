# frozen_string_literal: true

require "spec_helper"

RSpec.describe "search for a card type or a card with flash" do
  it "accepts instants and flash cards" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Teachings {1}{U}\nSorcery\nSearch your library for an instant card or a card with flash, reveal it, put it into your hand, then shuffle.\n")
    )
    expect(source).to include('card.any_type?("Instant") || card.flash?')
    expect { eval(source, TOPLEVEL_BINDING) }.not_to raise_error
  end
end
