# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"When ~ enters, draw a card, then choose a color. ~ becomes the chosen color.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Chromatic Eye {3}\nArtifact\nWhen ~ enters, draw a card, then choose a color. ~ becomes the chosen color.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedChromaticEye)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "when it enters" do
    let!(:hand_size) { p1.hand.cards.size }
    let!(:eye) { ResolvePermanent("Parsed Chromatic Eye", owner: p1) }

    it "draws a card and asks for a color" do
      expect(p1.hand.cards.size).to eq(hand_size + 1)
      expect(game.choices.first).to be_a(Magic::Choice::ChooseColorBecomes)
    end

    it "becomes the chosen color" do
      game.resolve_choice!(color: :red)

      expect(eye.colors).to eq([:red])
    end

    it "stays that color past end of turn" do
      game.resolve_choice!(color: :blue)
      current_turn.end!
      current_turn.cleanup!

      expect(eye.colors).to eq([:blue])
    end

    it "rejects a non-color" do
      expect { game.resolve_choice!(color: :purple) }.to raise_error(ArgumentError)
    end
  end
end
