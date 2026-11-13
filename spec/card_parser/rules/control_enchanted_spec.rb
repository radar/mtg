# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::ControlEnchanted do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Confiscate {4}{U}{U}\nEnchantment — Aura\nEnchant permanent\nYou control enchanted permanent.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:angel) { ResolvePermanent("Serra Angel", owner: p2) }

  def confiscate!(target)
    card = Card("Parsed Confiscate", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(blue: 6)
    p1.cast(card:) { _1.pay_mana(generic: { blue: 4 }, blue: 2).targeting(target) }
    game.stack.resolve!
    game.settle!
    p1.permanents.find { _1.name == "Parsed Confiscate" }
  end

  it "gives its controller control of the enchanted permanent while attached" do
    aura = confiscate!(angel)

    expect(angel.controller).to eq(p1)
    expect(angel.owner).to eq(p2)

    game.next_turn
    expect(angel.controller).to eq(p1)

    aura.destroy!
    game.settle!

    expect(angel.controller).to eq(p2)
  end

  it "works on a noncreature permanent" do
    forest = ResolvePermanent("Forest", owner: p2)
    confiscate!(forest)

    expect(forest.controller).to eq(p1)
  end
end
