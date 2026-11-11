# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"Kithkin spells and Soldier spells you cast cost {1} less to cast.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Banneret {1}{W}\nCreature — Kithkin Soldier\nKithkin spells and Soldier spells you cast cost {1} less to cast.\n2/1\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def cost_of(card)
    Magic::Actions::Cast.new(card:, player: card.owner, game:).mana_cost.cost
  end

  it "parses both types" do
    expect(Magic::CardParser::Rules::CostReduction.parse(text.lines[2].chomp).types).to eq(%w[kithkin soldier])
  end

  it "reduces its controller's Kithkin and Soldier spells, nobody else's, until it leaves" do
    banneret = ResolvePermanent("Parsed Banneret", owner: p1)

    expect(cost_of(Card("Clachan Festival", owner: p1))).to eq({ generic: 1, white: 1 })
    expect(cost_of(Card("Protector Of Gondor", owner: p1))).to eq({ generic: 2, white: 1 })
    expect(cost_of(Card("Grizzly Bears", owner: p1))).to eq({ generic: 1, green: 1 })
    expect(cost_of(Card("Protector Of Gondor", owner: p2))).to eq({ generic: 3, white: 1 })

    banneret.destroy!
    game.settle!

    expect(cost_of(Card("Protector Of Gondor", owner: p1))).to eq({ generic: 3, white: 1 })
  end
end
