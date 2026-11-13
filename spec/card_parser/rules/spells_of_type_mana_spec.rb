# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"{T}: Add {W}. Spend this mana only to cast an Angel spell.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Giada {1}{W}\nLegendary Creature — Angel\nFlying, vigilance\n{T}: Add {W}. Spend this mana only to cast an Angel spell.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:giada) { ResolvePermanent("Parsed Giada", owner: p1) }

  def tap_giada = p1.activate_ability(ability: giada.activated_abilities.first)

  it "adds white mana that only an Angel spell can use" do
    tap_giada

    expect(p1.mana_pool[:white]).to eq(0)
    expect(p1.restricted_mana.map(&:color)).to eq([:white])

    angel = Card("Serra Angel", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(white: 4)
    p1.cast(card: angel) { |a| a.pay_mana(generic: { white: 3 }, white: 2) }
    game.stack.resolve!

    expect(angel.zone).to be_battlefield
    expect(p1.restricted_mana).to be_empty
  end

  it "can't pay for a non-Angel spell" do
    tap_giada
    card = Card("Protector Of Gondor", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(white: 3)

    expect(Magic::Actions::Cast.new(card:, player: p1, game:).mana_cost.can_pay?(p1)).to be(false)
  end
end
