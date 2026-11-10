# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As ~ enters, choose a card name." do
  include_context "two player game"

  let(:text) { "Parsed Namer {2}\nArtifact\nAs ~ enters, choose a card name.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedNamer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "asks for a card name and stores it on the permanent" do
    namer = ResolvePermanent("Parsed Namer", owner: p1)
    game.settle!

    expect(game.choices.first).to be_a(Magic::Choice::ChooseCardNameForPermanent)
    game.resolve_choice!(choice: "Lightning Bolt")

    expect(namer.chosen_card_name).to eq("Lightning Bolt")
  end
end
