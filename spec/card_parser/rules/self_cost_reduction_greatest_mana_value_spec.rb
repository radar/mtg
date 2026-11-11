# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "~ costs {X} less to cast, where X is the greatest mana value among Elementals you control." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Flock {4}{U}
      Creature — Elemental
      ~ costs {X} less to cast, where X is the greatest mana value among Elementals you control.
      4/4
    TEXT
  end
  let(:ember) { "Parsed Ember {2}{R}\nCreature — Elemental\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card(ember)
  end

  let(:card) { Card("Parsed Flock", owner: p1).tap { p1.hand.add(_1) } }

  it "costs full price with no Elementals" do
    go_to_main_phase!
    ResolvePermanent("Grizzly Bears", owner: p1)

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(0)
  end

  it "costs less by the greatest mana value among your Elementals" do
    go_to_main_phase!
    ResolvePermanent("Parsed Ember", owner: p1)

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(-3)
  end

  it "ignores an opponent's Elementals" do
    go_to_main_phase!
    ResolvePermanent("Parsed Ember", owner: p2)

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(0)
  end
end
