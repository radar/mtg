# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Spells with the chosen name cost {3} more to cast." do
  include_context "two player game"

  let(:text) do
    "Parsed Taxer {2}\nArtifact\nAs ~ enters, choose a card name.\nSpells with the chosen name cost {3} more to cast.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTaxer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:taxer) { ResolvePermanent("Parsed Taxer", owner: p1) }

  before do
    game.settle!
    game.resolve_choice!(choice: "Lightning Bolt")
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  def cost_of(card)
    Magic::Actions::Cast.new(card: card, player: card.owner, game: game).mana_cost.cost
  end

  it "makes spells with the chosen name cost {3} more, for every player" do
    expect(cost_of(Card("Lightning Bolt", owner: p1))).to eq({ red: 1, generic: 3 })
    expect(cost_of(Card("Lightning Bolt", owner: p2))).to eq({ red: 1, generic: 3 })
  end

  it "does not tax a spell with a different name" do
    expect(cost_of(Card("Shock", owner: p1))).to eq({ red: 1 })
  end
end
