# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed '{1}{G}, Exile ~: Treefolk and Forests you control gain indestructible until end of turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Nursery {2}{G}\nCreature — Treefolk\n{1}{G}, Exile ~: Treefolk and Forests you control gain indestructible until end of turn.\n3/3\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:nursery) { ResolvePermanent("Parsed Nursery", owner: p1) }
  let!(:treefolk) { ResolvePermanent("Parsed Nursery", owner: p1) }
  let!(:forest) { ResolvePermanent("Forest", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:their_forest) { ResolvePermanent("Forest", owner: p2) }

  before do
    p1.add_mana(green: 2)
    p1.activate_ability(ability: nursery.activated_abilities.first) { _1.pay_mana(green: 1, generic: { green: 1 }) }
    game.stack.resolve!
    game.settle!
  end

  it "exiles itself as a cost" do
    expect(p1.creatures).not_to include(nursery)
    expect(game.exile.cards.map(&:name)).to include("Parsed Nursery")
  end

  it "makes your Treefolk and Forests indestructible" do
    expect(treefolk).to be_indestructible
    expect(forest).to be_indestructible
  end

  it "leaves other permanents alone" do
    expect(bears).not_to be_indestructible
    expect(their_forest).not_to be_indestructible
  end
end
