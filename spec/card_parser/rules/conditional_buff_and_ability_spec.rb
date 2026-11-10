# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As long as <condition>, ~ gets +N/+N and has an activated ability" do
  include_context "two player game"

  let(:text) do
    "Parsed Hoard Whelp {2}{R}\nCreature — Dragon\nAs long as there are seven or more cards in your graveyard, ~ gets +3/+3 and has \"{R}: ~ gets +1/+0 until end of turn.\"\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHoardWhelp)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def fill_graveyard(count)
    count.times { Card("Grizzly Bears", owner: p1).tap { p1.graveyard.add(_1) } }
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is a plain 2/2 with no ability below the threshold" do
    whelp = ResolvePermanent("Parsed Hoard Whelp")
    fill_graveyard(6)

    expect([whelp.power, whelp.toughness]).to eq([2, 2])
    expect(whelp.activated_abilities).to be_empty
  end

  it "gets +3/+3 and the pump ability at the threshold" do
    whelp = ResolvePermanent("Parsed Hoard Whelp")
    fill_graveyard(7)

    expect([whelp.power, whelp.toughness]).to eq([5, 5])
    expect(whelp.activated_abilities.size).to eq(1)
  end

  it "pumps with the granted ability" do
    whelp = ResolvePermanent("Parsed Hoard Whelp")
    fill_graveyard(7)
    p1.add_mana(red: 1)
    p1.activate_ability(ability: whelp.activated_abilities.first) { |a| a.pay_mana(red: 1) }
    game.stack.resolve!
    game.tick!

    expect(whelp.power).to eq(6)
  end
end
