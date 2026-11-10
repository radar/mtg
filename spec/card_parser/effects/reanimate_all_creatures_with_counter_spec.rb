# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{W/B}{W/B}{W/B}, Sacrifice six Blood tokens: Return each creature card from your graveyard to the battlefield with a finality counter on it. Those creatures are Vampires in addition to their other types." do
  include_context "two player game"

  let(:text) do
    "Parsed Famine Engine {B}\nArtifact\n" \
      "{W/B}{W/B}{W/B}, Sacrifice six Blood tokens: Return each creature card from your graveyard to the battlefield with a finality counter on it. Those creatures are Vampires in addition to their other types.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedFamineEngine)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:engine) { ResolvePermanent("Parsed Famine Engine", owner: p1) }

  def blood = p1.permanents.select { _1.name == "Blood" }

  def reanimate!(tokens)
    p1.add_mana(black: 3)
    p1.activate_ability(ability: engine.activated_abilities.first) do
      _1.pay_mana(black: 3)
      _1.pay_sacrifice(tokens)
    end
    game.stack.resolve!
    game.settle!
  end

  before do
    6.times { engine.create_token(token: Magic::Tokens::Blood) }
    game.settle!
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    p1.graveyard.add(Card("Serra Angel", owner: p1))
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns every creature card with a finality counter, as Vampires" do
    reanimate!(blood)

    returned = p1.creatures
    expect(returned.map(&:name)).to contain_exactly("Grizzly Bears", "Serra Angel")
    expect(returned).to all(satisfy { _1.type?("Vampire") })
    expect(returned).to all(satisfy { _1.counters.of_type(Magic::Counters["finality"]).count == 1 })
    expect(blood).to be_empty
  end

  it "needs six Blood tokens" do
    blood.last.sacrifice!
    expect { reanimate!(blood) }.to raise_error(Magic::IllegalAction)
  end
end
