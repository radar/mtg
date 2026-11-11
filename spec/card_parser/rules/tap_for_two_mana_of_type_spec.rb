# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{T}: Add two mana in any combination of colors. Spend this mana only to cast Elemental spells or activate abilities of Elemental sources.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Spark Braider {1}{R}\nCreature — Elemental Bard\n{T}: Add two mana in any combination of colors. Spend this mana only to cast Elemental spells or activate abilities of Elemental sources.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSparkBraider)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:braider) { ResolvePermanent("Parsed Spark Braider", owner: p1) }

  def tap_for(mix)
    p1.activate_ability(ability: braider.activated_abilities.first) { |a| a.choose(mix) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds two mana in any combination of colors, as restricted mana" do
    tap_for(%i[red blue])

    expect(p1.restricted_mana.map(&:color)).to contain_exactly(:red, :blue)
    expect(p1.mana_pool.values.sum).to eq(0)
  end

  it "allows two of the same color" do
    tap_for(:green)

    expect(p1.restricted_mana.map(&:color)).to eq(%i[green green])
  end

  it "rejects a combination that is not two mana" do
    expect { tap_for(%i[red]) }.to raise_error(ArgumentError)
  end

  it "cannot pay for a spell of another type" do
    tap_for(%i[green green])
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    action = Magic::Actions::Cast.new(card: bears, player: p1, game: game)

    expect(action.mana_cost.can_pay?(p1)).to eq(false)
  end

  it "pays for a spell of the named type" do
    tap_for(%i[green green])
    spell = Card("Luminollusk", owner: p1)
    p1.hand.add(spell)
    p1.add_mana(green: 2)
    action = Magic::Actions::Cast.new(card: spell, player: p1, game: game)

    expect(action.mana_cost.can_pay?(p1)).to eq(true)
  end
end
