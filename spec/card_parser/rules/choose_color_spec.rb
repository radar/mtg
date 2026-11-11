# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"As ~ enters, choose a color.\"" do
  include_context "two player game"

  let(:text) { "Parsed Color Stone {2}\nArtifact\nAs ~ enters, choose a color.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedColorStone)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "asks for a color when it enters and remembers the answer" do
    stone = ResolvePermanent("Parsed Color Stone", owner: p1)
    expect(game.choices.first).to be_a(Magic::Choice::ChooseColorForPermanent)

    game.resolve_choice!(color: :red)
    game.tick!

    expect(stone.card.chosen_color).to eq(:red)
  end

  it "rejects a non-color" do
    ResolvePermanent("Parsed Color Stone", owner: p1)
    expect { game.resolve_choice!(color: :purple) }.to raise_error(ArgumentError)
  end
end
