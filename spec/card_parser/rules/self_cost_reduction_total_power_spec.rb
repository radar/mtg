# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"This spell costs {X} less to cast, where X is the total power of creatures you control.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Ghalta {10}{G}{G}\nLegendary Creature — Elder Dinosaur\n" \
      "This spell costs {X} less to cast, where X is the total power of creatures you control.\nTrample\n12/12\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def cost_of(card)
    Magic::Actions::Cast.new(card:, player: card.owner, game:).mana_cost.cost
  end

  it "costs less by the total power of its caster's creatures" do
    ResolvePermanent("Serra Angel", owner: p1)
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Serra Angel", owner: p2)

    expect(cost_of(Card("Parsed Ghalta", owner: p1))).to eq({ generic: 4, green: 2 })
  end

  it "costs full price with no creatures and never reduces colored mana" do
    expect(cost_of(Card("Parsed Ghalta", owner: p1))).to eq({ generic: 10, green: 2 })

    3.times { ResolvePermanent("Serra Angel", owner: p1) }
    expect(cost_of(Card("Parsed Ghalta", owner: p1))).to eq({ generic: 0, green: 2 })
  end
end
