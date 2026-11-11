# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Spells you cast of the chosen type cost {1} less to cast.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Pebble {3}\nArtifact\nAs ~ enters, choose a creature type.\nSpells you cast of the chosen type cost {1} less to cast.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPebble)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Pebble", owner: p1)
    game.resolve_choice!(creature_type: "Pegasus")
    game.tick!
  end

  def cost_of(card)
    Magic::Actions::Cast.new(card:, player: card.owner, game:).mana_cost.cost
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reduces the controller's spells of the chosen type" do
    expect(cost_of(Card("Vryn Wingmare", owner: p1))).to eq({ generic: 1, white: 1 })
  end

  it "does not reduce the opponent's spells" do
    expect(cost_of(Card("Vryn Wingmare", owner: p2))).to eq({ generic: 2, white: 1 })
  end

  it "leaves spells of other types alone" do
    expect(cost_of(Card("Grizzly Bears", owner: p1))).to eq({ generic: 1, green: 1 })
  end
end
