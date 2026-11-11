# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "−3: Destroy target artifact, enchantment, or creature with flying." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Reid {3}{G}{G}\nLegendary Planeswalker — Vivien\n−3: Destroy target artifact, enchantment, or creature with flying.\nLoyalty: 5\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Reid", owner: p1)) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "targets artifacts, enchantments and flying creatures only" do
    ring = ResolvePermanent("Sol Ring", owner: p2)
    anthem = ResolvePermanent("Glorious Anthem", owner: p2)
    angel = ResolvePermanent("Serra Angel", owner: p2)
    bears = ResolvePermanent("Grizzly Bears", owner: p2)

    choices = walker.loyalty_abilities[0].target_choices
    expect(choices).to include(ring, anthem, angel)
    expect(choices).not_to include(bears)
  end

  it "destroys the flying creature, paying 3 loyalty" do
    angel = ResolvePermanent("Serra Angel", owner: p2)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0]) { _1.targeting(angel) }
    expect(walker.loyalty).to eq(2)
    game.stack.resolve!
    game.settle!
    expect(angel.zone).to be_nil
  end
end
