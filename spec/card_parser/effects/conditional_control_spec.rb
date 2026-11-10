# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"If you control an X, <plain effect>\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Eldrazi Mend {G}\nInstant\nIf you control an Eldrazi, you gain 3 life.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEldraziMend)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gains 3 life when you control an Eldrazi" do
    ResolvePermanent("Eldrazi Ravager", owner: p1)
    cast_and_resolve(card: Card("Parsed Eldrazi Mend", owner: p1), player: p1)
    expect(p1.life).to eq(23)
  end

  it "does nothing without an Eldrazi" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    cast_and_resolve(card: Card("Parsed Eldrazi Mend", owner: p1), player: p1)
    expect(p1.life).to eq(20)
  end
end
