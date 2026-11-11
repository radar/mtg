# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Spend this mana only to cast a spell of the chosen type or activate an ability of a source of the chosen type.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Chosen Realms\nLand\nAs ~ enters, choose a creature type.\n{T}: Add one mana of any color. Spend this mana only to cast a spell of the chosen type or activate an ability of a source of the chosen type.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedChosenRealms)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:realms) { ResolvePermanent("Parsed Chosen Realms", owner: p1) }

  def tap_for(color)
    realms.untap!
    p1.activate_ability(ability: realms.activated_abilities.first) { |a| a.choose(color) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "with Pegasus chosen" do
    before { game.resolve_choice!(creature_type: "Pegasus") }

    it "adds restricted mana, not plain pool mana" do
      tap_for(:white)

      expect(p1.mana_pool[:white]).to eq(0)
      expect(p1.restricted_mana.map(&:color)).to eq([:white])
    end

    it "pays for a spell of the chosen type" do
      tap_for(:white)
      card = Card("Vryn Wingmare", owner: p1)
      p1.hand.add(card)
      p1.add_mana(white: 2)

      p1.cast(card:) { |a| a.pay_mana(generic: { white: 2 }, white: 1) }
      game.stack.resolve!
      game.settle!

      expect(card.zone).to be_a(Magic::Zones::Battlefield)
      expect(p1.restricted_mana).to be_empty
    end

    it "cannot pay for a spell of another type" do
      tap_for(:green)
      bears = Card("Grizzly Bears", owner: p1)
      p1.hand.add(bears)
      action = Magic::Actions::Cast.new(card: bears, player: p1, game: game)

      expect(action.mana_cost.can_pay?(p1)).to eq(false)
    end
  end
end
